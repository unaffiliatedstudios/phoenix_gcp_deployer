if System.find_executable("terraform") do
  ExUnit.start()
else
  IO.puts(:stderr, "terraform not found: skipping Terraform syntax tests")
  ExUnit.start(exclude: [:terraform])
end

Ecto.Adapters.SQL.Sandbox.mode(PhoenixGcpDeployer.Repo, :manual)
