defmodule PhoenixGcpDeployer.TemplateEngine.EngineTest do
  use ExUnit.Case, async: true

  use ExUnitProperties

  alias PhoenixGcpDeployer.TemplateEngine.Engine

  @base_context %{
    app_name: "my_app",
    environment: "production",
    gcp_project_id: "my-gcp-project",
    gcp_region: "us-central1",
    gcp_zone: "us-central1-a",
    elixir_version: "1.17",
    otp_version: "27",
    db_tier: "db-f1-micro",
    db_version: "POSTGRES_15",
    db_disk_size_gb: 10,
    min_instances: 1,
    max_instances: 10,
    memory_mb: 512,
    cpu_count: 1,
    use_vpc: true,
    enable_cdn: false,
    enable_armor: false,
    enable_secret_manager: true,
    ssl_policy: "modern",
    domain_name: nil
  }

  describe "generate_all/1" do
    test "VM package connects privately without provisioning a managed database" do
      context = Map.put(@base_context, :db_provider, "compute_engine")
      assert {:ok, files} = Engine.generate_all(context)
      assert files.terraform_main =~ "PRIVATE_RANGES_ONLY"
      assert files.terraform_main =~ "network_interfaces"
      assert files.terraform_main =~ "google_secret_manager_secret_iam_member"
      assert files.terraform_main =~ "secret_key_ref"
      assert files.terraform_variables =~ "my-app-production"

      for excluded <- ~w(google_sql_ cloud_sql /cloudsql cloudsql.client secret_data allUsers) do
        refute Enum.any?(files, fn {_, body} -> String.contains?(body, excluded) end)
      end
    end

    test "rejects incomplete VM configuration and unknown providers" do
      context = Map.put(@base_context, :db_provider, "compute_engine")

      for option <- [:use_vpc, :enable_secret_manager] do
        assert {:error, :vm_requires_private_access} =
                 Engine.generate_all(Map.put(context, option, false))
      end

      assert {:error, :unknown_database_provider} =
               Engine.generate_all(%{context | db_provider: "other"})
    end

    test "generates all expected file types" do
      assert {:ok, files} = Engine.generate_all(@base_context)

      assert Map.has_key?(files, :dockerfile)
      assert Map.has_key?(files, :terraform_main)
      assert Map.has_key?(files, :terraform_variables)
      assert Map.has_key?(files, :terraform_outputs)
      assert Map.has_key?(files, :cloudbuild)
    end

    test "all generated files are non-empty strings" do
      assert {:ok, files} = Engine.generate_all(@base_context)

      Enum.each(files, fn {key, content} ->
        assert is_binary(content), "#{key} should be a string"
        assert String.length(content) > 0, "#{key} should not be empty"
      end)
    end

    test "dockerfile contains app name" do
      assert {:ok, %{dockerfile: content}} = Engine.generate_all(@base_context)
      assert String.contains?(content, "my_app")
    end

    test "dockerfile contains elixir version" do
      assert {:ok, %{dockerfile: content}} = Engine.generate_all(@base_context)
      assert String.contains?(content, "1.17")
    end

    test "dockerfile contains non-root USER instruction" do
      assert {:ok, %{dockerfile: content}} = Engine.generate_all(@base_context)
      assert String.contains?(content, "USER appuser")
    end

    test "terraform main contains app name" do
      assert {:ok, %{terraform_main: content}} = Engine.generate_all(@base_context)
      assert String.contains?(content, "my_app")
    end

    test "terraform main contains GCP project ID" do
      assert {:ok, %{terraform_main: content}} = Engine.generate_all(@base_context)
      assert String.contains?(content, "my-gcp-project")
    end

    test "terraform includes VPC when use_vpc is true" do
      assert {:ok, %{terraform_main: content}} =
               Engine.generate_all(%{@base_context | use_vpc: true})

      assert String.contains?(content, "google_compute_network")
    end

    test "terraform excludes VPC when use_vpc is false" do
      assert {:ok, %{terraform_main: content}} =
               Engine.generate_all(%{@base_context | use_vpc: false})

      refute String.contains?(content, "vpc_access_connector")
    end

    test "terraform includes secret manager when enabled" do
      assert {:ok, %{terraform_main: content}} =
               Engine.generate_all(%{@base_context | enable_secret_manager: true})

      assert String.contains?(content, "google_secret_manager_secret")
    end

    test "terraform excludes secret manager when disabled" do
      assert {:ok, %{terraform_main: content}} =
               Engine.generate_all(%{@base_context | enable_secret_manager: false})

      refute String.contains?(content, "google_secret_manager_secret")
    end

    test "terraform includes cloud armor when enabled" do
      assert {:ok, %{terraform_main: content}} =
               Engine.generate_all(%{@base_context | enable_armor: true})

      assert String.contains?(content, "google_compute_security_policy")
    end

    test "terraform variables contain correct defaults" do
      assert {:ok, %{terraform_variables: content}} = Engine.generate_all(@base_context)
      assert String.contains?(content, "us-central1")
      assert String.contains?(content, "db-f1-micro")
    end

    test "cloudbuild contains GCP project ID" do
      assert {:ok, %{cloudbuild: content}} = Engine.generate_all(@base_context)
      assert String.contains?(content, "my-gcp-project")
    end

    test "cloudbuild contains region" do
      assert {:ok, %{cloudbuild: content}} = Engine.generate_all(@base_context)
      assert String.contains?(content, "us-central1")
    end

    test "production deployment has deletion_protection enabled in terraform" do
      assert {:ok, %{terraform_main: content}} =
               Engine.generate_all(%{@base_context | environment: "production"})

      assert String.contains?(content, "deletion_protection = true")
    end

    test "staging deployment has deletion_protection disabled in terraform" do
      assert {:ok, %{terraform_main: content}} =
               Engine.generate_all(%{@base_context | environment: "staging"})

      assert String.contains?(content, "deletion_protection = false")
    end
  end

  describe "Cloud SQL package" do
    test "leaves Terraform interpolation unescaped" do
      assert {:ok, files} = Engine.generate_all(@base_context)
      refute files.terraform_main =~ "\\${"

      assert files.terraform_main =~
               "serviceAccount:${google_service_account.my_app_runtime.email}"
    end

    test "Cloud Run neither references itself nor sets the reserved PORT variable" do
      assert {:ok, %{terraform_main: main}} = Engine.generate_all(@base_context)
      refute main =~ "google_cloud_run_v2_service.my_app.uri"
      refute main =~ ~s("PORT")
      assert main =~ "container_port = 4000"
      assert main =~ "my-app-production-${data.google_project.current.number}"
    end

    test "uses hyphens in GCP names consistently and keeps Terraform addresses" do
      assert {:ok, files} = Engine.generate_all(@base_context)

      for name <- ~w(my-app-network my-app-subnet my-app-connector my-app-runtime
                     my-app-db-${var.environment} my-app-production) do
        assert files.terraform_main =~ ~s("#{name}")
      end

      assert files.terraform_main =~ ~s(repository_id = "my-app")
      assert files.terraform_main =~ ~s(resource "google_cloud_run_v2_service" "my_app")
      assert files.terraform_outputs =~ "${var.gcp_project_id}/my-app"
      assert files.cloudbuild =~ "my-gcp-project/my-app/my_app:$COMMIT_SHA"
      assert files.cloudbuild =~ "'my-app-production'"
    end

    test "direct rendering derives the same GCP names as generate_all/1" do
      assert {:ok, files} = Engine.generate_all(@base_context)

      templates = [
        terraform_main: "terraform/main.tf.eex",
        terraform_outputs: "terraform/outputs.tf.eex",
        cloudbuild: "cloudbuild.yaml.eex"
      ]

      for {key, template} <- templates,
          context <- [@base_context, Map.put(@base_context, :resource_name, "other")] do
        assert {:ok, content} = Engine.render_template(template, context)
        assert content == files[key]
      end
    end

    test "invalid application names return errors without raising" do
      invalid = [nil, "", 123, :my_app, "MyApp", "1app", "my app", "my_app_", "a\"b", "app\n"]
      contexts = Enum.map(invalid, &%{@base_context | app_name: &1})

      for context <- [Map.delete(@base_context, :app_name) | contexts] do
        assert {:error, :invalid_app_name} = Engine.generate_all(context)

        for template <- ~w(terraform/main.tf.eex terraform/outputs.tf.eex cloudbuild.yaml.eex) do
          assert {:error, {:render_error, ^template}} = Engine.render_template(template, context)
        end
      end

      for name <- [nil, "", 123, :my_app, "MyApp", "my app"] do
        context = Map.merge(@base_context, %{app_name: name, db_provider: "compute_engine"})
        assert {:error, :invalid_vm_names} = Engine.generate_all(context)
      end
    end

    @tag :terraform
    @tag :tmp_dir
    test "both providers render parseable Terraform for every option", %{tmp_dir: dir} do
      cloud_sql =
        for vpc <- [true, false], armor <- [true, false], secrets <- [true, false] do
          %{@base_context | use_vpc: vpc, enable_armor: armor, enable_secret_manager: secrets}
        end

      contexts = [Map.put(@base_context, :db_provider, "compute_engine") | cloud_sql]

      for {context, index} <- Enum.with_index(contexts) do
        assert {:ok, files} = Engine.generate_all(context)

        for key <- [:terraform_main, :terraform_variables, :terraform_outputs] do
          File.write!(Path.join(dir, "#{index}_#{key}.tf"), Map.fetch!(files, key))
        end
      end

      {output, status} =
        System.cmd("terraform", ["fmt", "-no-color", dir], stderr_to_stdout: true)

      assert status == 0, output
    end
  end

  describe "render_template/2" do
    test "only exact bundled names are accepted" do
      for name <- ["./dockerfile.eex", "terraform/../dockerfile.eex", "../README.md"] do
        assert {:error, {:template_not_found, ^name}} =
                 Engine.render_template(name, @base_context)
      end
    end

    test "returns error for non-existent template" do
      assert {:error, {:template_not_found, "nonexistent.eex"}} =
               Engine.render_template("nonexistent.eex", @base_context)
    end
  end

  describe "generate_all/1 property tests" do
    property "app_name always appears in all generated files" do
      check all(
              app_name <-
                StreamData.string([?a..?z, ?0..?9, ?_], min_length: 1, max_length: 18)
                |> StreamData.map(&("a" <> &1 <> "z"))
            ) do
        context = %{@base_context | app_name: app_name}

        assert {:ok, files} = Engine.generate_all(context)

        Enum.each(files, fn {_key, content} ->
          assert String.contains?(content, app_name)
        end)
      end
    end
  end
end
