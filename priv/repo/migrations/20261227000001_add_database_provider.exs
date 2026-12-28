defmodule PhoenixGcpDeployer.Repo.Migrations.AddDatabaseProvider do
  use Ecto.Migration

  def change do
    alter table(:deployments) do
      add :db_provider, :string, null: false, default: "cloud_sql"
      add :vm_monthly_cents, :integer
    end
  end
end
