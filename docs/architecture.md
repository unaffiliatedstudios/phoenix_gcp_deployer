# How the deployer works

The Phoenix application helps an operator configure a deployment and generate files. The target Phoenix service has its own release, database and infrastructure lifecycle. Running the deployer's Ecto migrations only updates the deployer's database.

## Trace a wizard change

| Step | Code | Responsibility |
| --- | --- | --- |
| Start | [Router](../lib/phoenix_gcp_deployer_web/router.ex) and [DeployLive.Index](../lib/phoenix_gcp_deployer_web/live/deploy_live/index.ex) | Serve the wizard at `/deploy`, parse events and maintain configuration in LiveView assigns. |
| Inspect a repository | [GithubAnalyzer.Analyzer](../lib/phoenix_gcp_deployer/github_analyzer/analyzer.ex) | Detect project settings from GitHub. Treat repository content as untrusted input. |
| Represent settings | [Deployment](../lib/phoenix_gcp_deployer/deployments/deployment.ex) | Define fields and changeset rules. Check the event path too. Constructing a struct directly bypasses changeset validation. |
| Estimate and check | [Calculator](../lib/phoenix_gcp_deployer/cost_calculator/calculator.ex) and [Checker](../lib/phoenix_gcp_deployer/security_checker/checker.ex) | Estimate monthly costs and score the proposed configuration. Neither establishes what currently runs in GCP. |
| Generate | [Engine](../lib/phoenix_gcp_deployer/template_engine/engine.ex) | Build context and render bundled EEx templates for Docker, Cloud Build and Terraform. |
| View saved work | [DeployLive.Show](../lib/phoenix_gcp_deployer_web/live/deploy_live/show.ex) | Retrieve a saved project by ID at `/deploy/:id`. |

## Database choice

`db_provider` defaults to `cloud_sql`. Choosing `compute_engine` selects the existing PostgreSQL VM package. Its build publishes an image. The Terraform package defines a Cloud Run service and two secret access grants. The operator manages the VM, private connectivity, database migrations and recovery. See the [setup instructions](../README.md).

Keep the proposed [offline audit](roadmap.md) independent of LiveView, Ecto startup and provider selection. It should accept observed evidence even when the wizard never generated the deployment.
