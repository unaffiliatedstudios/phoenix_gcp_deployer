defmodule PhoenixGcpDeployer.TemplateEngine.Engine do
  @moduledoc """
  Generates deployment configuration files from EEx templates.

  Only the bundled templates are compiled. Values still need validation
  for the destination format before generated files are applied.
  """

  require EEx

  @templates [
    {"vm/main.tf.eex", :vm_main, ~w(min_instances max_instances cpu_count memory_mb)a},
    {"vm/variables.tf.eex", :vm_variables, ~w(gcp_project_id gcp_region service_name)a},
    {"vm/outputs.tf.eex", :vm_outputs, []},
    {"vm/cloudbuild.yaml.eex", :vm_cloudbuild, ~w(gcp_region service_name)a},
    {"dockerfile.eex", :dockerfile, ~w(app_name elixir_version otp_version)a},
    {"cloudbuild.yaml.eex", :cloudbuild,
     ~w(app_name environment gcp_project_id gcp_region resource_name)a},
    {"terraform/main.tf.eex", :terraform_main,
     ~w(app_name db_version enable_armor enable_secret_manager environment gcp_project_id
        resource_name use_vpc)a},
    {"terraform/variables.tf.eex", :terraform_variables,
     ~w(app_name cpu_count db_disk_size_gb db_tier domain_name environment gcp_project_id
        gcp_region gcp_zone max_instances memory_mb min_instances)a},
    {"terraform/outputs.tf.eex", :terraform_outputs, ~w(app_name resource_name)a}
  ]

  for {file, name, keys} <- @templates do
    path = Path.expand("../../../priv/templates/#{file}", __DIR__)
    EEx.function_from_file(:defp, name, path, keys)
  end

  @type render_context :: %{
          app_name: String.t(),
          environment: String.t(),
          gcp_project_id: String.t(),
          gcp_region: String.t(),
          gcp_zone: String.t(),
          elixir_version: String.t(),
          otp_version: String.t(),
          db_tier: String.t(),
          db_version: String.t(),
          db_disk_size_gb: pos_integer(),
          min_instances: non_neg_integer(),
          max_instances: pos_integer(),
          memory_mb: pos_integer(),
          cpu_count: pos_integer(),
          use_vpc: boolean(),
          enable_cdn: boolean(),
          enable_armor: boolean(),
          enable_secret_manager: boolean(),
          ssl_policy: String.t(),
          domain_name: String.t() | nil
        }

  @type generated_files :: %{
          dockerfile: String.t(),
          terraform_main: String.t(),
          terraform_variables: String.t(),
          terraform_outputs: String.t(),
          cloudbuild: String.t()
        }

  @doc """
  Generates all deployment files for the given context.

  Returns a map with file names and their rendered content.
  """
  @spec generate_all(render_context()) :: {:ok, generated_files()} | {:error, term()}
  def generate_all(context) do
    case Map.get(context, :db_provider, "cloud_sql") do
      "cloud_sql" -> cloud_sql_package(context)
      "compute_engine" -> vm_package(context)
      _ -> {:error, :unknown_database_provider}
    end
  end

  # GCP names reject underscores. Terraform addresses and database names keep app_name.
  defp cloud_sql_package(ctx) do
    with {:ok, _name} <- resource_name(ctx), do: package(ctx, "terraform/", "")
  end

  defp resource_name(ctx) do
    name = ctx |> Map.get(:app_name) |> hyphenate()

    if Regex.match?(~r/\A[a-z]([a-z0-9-]*[a-z0-9])?\z/, name),
      do: {:ok, name},
      else: {:error, :invalid_app_name}
  end

  # Always derived from app_name. An invalid name leaves the key absent so rendering fails.
  defp put_resource_name(ctx) do
    case resource_name(ctx) do
      {:ok, name} -> Map.put(ctx, :resource_name, name)
      {:error, _reason} -> Map.delete(ctx, :resource_name)
    end
  end

  defp hyphenate(name) when is_binary(name), do: String.replace(name, "_", "-")
  defp hyphenate(_name), do: ""

  defp vm_package(ctx) do
    service = hyphenate(Map.get(ctx, :app_name)) <> "-" <> ctx.environment

    cond do
      not ctx.use_vpc or not ctx.enable_secret_manager ->
        {:error, :vm_requires_private_access}

      ctx.enable_armor or ctx.enable_cdn ->
        {:error, :unsupported_vm_options}

      not Enum.all?([service, ctx.gcp_project_id, ctx.gcp_region], &valid_name?/1) ->
        {:error, :invalid_vm_names}

      not Enum.all?(
        [ctx.min_instances, ctx.max_instances, ctx.cpu_count, ctx.memory_mb],
        &is_integer/1
      ) ->
        {:error, :invalid_vm_limits}

      true ->
        package(Map.put(ctx, :service_name, service), "vm/", "vm/")
    end
  end

  defp valid_name?(value) do
    is_binary(value) and Regex.match?(~r/\A[a-z][a-z0-9-]{0,61}[a-z0-9]\z/, value)
  end

  defp package(context, tf, build) do
    with {:ok, dockerfile} <- render_template("dockerfile.eex", context),
         {:ok, tf_main} <- render_template(tf <> "main.tf.eex", context),
         {:ok, tf_vars} <- render_template(tf <> "variables.tf.eex", context),
         {:ok, tf_outputs} <- render_template(tf <> "outputs.tf.eex", context),
         {:ok, cloudbuild} <- render_template(build <> "cloudbuild.yaml.eex", context) do
      {:ok,
       %{
         dockerfile: dockerfile,
         terraform_main: tf_main,
         terraform_variables: tf_vars,
         terraform_outputs: tf_outputs,
         cloudbuild: cloudbuild
       }}
    end
  end

  @doc "Renders an exact bundled template name without opening files at runtime."
  @spec render_template(String.t(), render_context()) :: {:ok, String.t()} | {:error, term()}
  for {file, name, keys} <- @templates do
    args =
      for key <- keys, do: quote(do: Map.fetch!(unquote(Macro.var(:context, nil)), unquote(key)))

    def render_template(unquote(file), context) do
      context = put_resource_name(context)
      _ = context
      {:ok, unquote(name)(unquote_splicing(args))}
    rescue
      _ -> {:error, {:render_error, unquote(file)}}
    end
  end

  def render_template(name, _context), do: {:error, {:template_not_found, name}}

  @doc """
  Builds the render context from a deployment struct and analysis result.
  """
  @spec build_context(map(), map()) :: render_context()
  def build_context(deployment, analysis \\ %{}) do
    %{
      app_name: analysis[:name] || "myapp",
      environment: deployment.environment,
      gcp_project_id: deployment.gcp_project_id || "",
      gcp_region: deployment.gcp_region,
      gcp_zone: deployment.gcp_zone,
      elixir_version: analysis[:elixir_version] || "1.18",
      otp_version: "27",
      db_provider: Map.get(deployment, :db_provider, "cloud_sql"),
      db_tier: deployment.db_tier,
      db_version: deployment.db_version,
      db_disk_size_gb: deployment.db_disk_size_gb,
      min_instances: deployment.min_instances,
      max_instances: deployment.max_instances,
      memory_mb: deployment.memory_mb,
      cpu_count: deployment.cpu_count,
      use_vpc: deployment.use_vpc,
      enable_cdn: deployment.enable_cdn,
      enable_armor: deployment.enable_armor,
      enable_secret_manager: deployment.enable_secret_manager,
      ssl_policy: deployment.ssl_policy,
      domain_name: deployment.domain_name
    }
  end
end
