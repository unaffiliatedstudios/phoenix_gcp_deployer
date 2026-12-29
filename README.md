# PhoenixGcpDeployer

## Choose PostgreSQL hosting

Run `mix ecto.migrate` in the deployer after upgrading. Cloud SQL remains the
default. In Database, choose **Compute Engine · Existing PostgreSQL VM** to
connect a new Cloud Run service to a PostgreSQL server you already operate.
Leave the VM estimate blank to show a subtotal, or enter your monthly share of
compute, disk, snapshots and network costs in USD. A zero is an explicit estimate.
The remaining prices are static estimates.

### Connect an existing VM

1. Configure PostgreSQL, a dedicated app role, verified TLS, backups and restore
   tests. Restrict the VM firewall and PostgreSQL access rules to the intended
   clients. Confirm the database is reachable privately from your regional
   Direct VPC egress subnet. You maintain the VM, OS updates and availability.
2. Enable the required APIs and prepare a dedicated Cloud Run runtime account,
   VPC and subnet, Artifact Registry repository and two Secret Manager secrets
   in the same project. Store the private PostgreSQL connection URL and Phoenix
   secret key in Secret Manager. Keep values out of the wizard and Terraform.
3. Review the generated Dockerfile for your image tags, assets and release.
   Verify your release reads PHX_HOST, PORT, DATABASE_URL and SECRET_KEY_BASE.
   Run Cloud Build with the _REPOSITORY substitution. It publishes an image only.
4. Use **new Terraform state** and a new service name. Switching templates
   against existing state could schedule deletion of managed resources.
   The default service name combines the app and environment with underscores
   converted to hyphens. Supply inputs like these in terraform.tfvars.

```hcl
network                = "app-network"
subnetwork             = "app-subnet"
runtime_account        = "web@demo-project.iam.gserviceaccount.com"
hostname               = "app.example.org"
image                  = "us-central1-docker.pkg.dev/demo-project/apps/my-app-staging@sha256:REPLACE_WITH_DIGEST"
database_url_secret    = "staging_DATABASE_URL"
secret_key_base_secret = "staging_SECRET_KEY_BASE"
secret_versions        = { DATABASE_URL = 1, SECRET_KEY_BASE = 1 }
```

Run `terraform init`, `terraform validate` and `terraform plan`. Expect a Cloud Run
service and two secret-level access grants. Review the plan before applying.
Arrange migrations separately from a trusted runner with private connectivity.
Verify a fresh database connection and TLS before routing traffic. Public
invocation, domain mapping, CDN and Armor are outside this template.
The package creates no VM and performs no data migration.

## Working on the deployer

Start with the [engineering handoff](docs/handoff.md) for the current baseline, [architecture](docs/architecture.md) and [shared development workflow](docs/workstreams.md).

## Local development

To start your Phoenix server:

  * Run `mix setup` to install and setup dependencies
  * Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

Ready to run in production? Please [check our deployment guides](https://hexdocs.pm/phoenix/deployment.html).

## Learn more

  * Official website: https://www.phoenixframework.org/
  * Guides: https://hexdocs.pm/phoenix/overview.html
  * Docs: https://hexdocs.pm/phoenix
  * Forum: https://elixirforum.com/c/phoenix-forum
  * Source: https://github.com/phoenixframework/phoenix
