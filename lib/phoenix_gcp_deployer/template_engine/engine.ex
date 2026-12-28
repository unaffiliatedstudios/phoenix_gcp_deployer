defmodule PhoenixGcpDeployer.TemplateEngine.Engine do
  @moduledoc """
  Generates deployment configuration files from EEx templates.

  Only the bundled templates are compiled. Values still need validation
  for the destination format before generated files are applied.
  """

  require EEx

  @templates [
    {"dockerfile.eex", :dockerfile, ~w(app_name elixir_version otp_version)a},
    {"cloudbuild.yaml.eex", :cloudbuild, ~w(app_name environment gcp_project_id gcp_region)a},
    {"terraform/main.tf.eex", :terraform_main,
     ~w(app_name db_version enable_armor enable_secret_manager environment gcp_project_id use_vpc)a},
    {"terraform/variables.tf.eex", :terraform_variables,
     ~w(app_name cpu_count db_disk_size_gb db_tier domain_name environment gcp_project_id
        gcp_region gcp_zone max_instances memory_mb min_instances)a},
    {"terraform/outputs.tf.eex", :terraform_outputs, [:app_name]}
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
    with {:ok, dockerfile} <- render_template("dockerfile.eex", context),
         {:ok, tf_main} <- render_template("terraform/main.tf.eex", context),
         {:ok, tf_vars} <- render_template("terraform/variables.tf.eex", context),
         {:ok, tf_outputs} <- render_template("terraform/outputs.tf.eex", context),
         {:ok, cloudbuild} <- render_template("cloudbuild.yaml.eex", context) do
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
    args = for key <- keys, do: quote(do: Map.fetch!(unquote(Macro.var(:context, nil)), unquote(key)))

    def render_template(unquote(file), context) do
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
      app_name: Map.get(analysis, :name, "myapp"),
      environment: deployment.environment,
      gcp_project_id: deployment.gcp_project_id || "",
      gcp_region: deployment.gcp_region,
      gcp_zone: deployment.gcp_zone,
      elixir_version: Map.get(analysis, :elixir_version, "1.18"),
      otp_version: "27",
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
