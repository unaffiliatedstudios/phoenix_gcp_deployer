defmodule PhoenixGcpDeployerWeb.PageControllerTest do
  use PhoenixGcpDeployerWeb.ConnCase

  test "GET / redirects to LiveView", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert [policy] = get_resp_header(conn, "content-security-policy")
    assert policy =~ "default-src 'self'"
    assert policy =~ "frame-ancestors 'none'"
    assert policy =~ "object-src 'none'"

    # The root route is now a LiveView - it returns a 200 with the LiveView HTML
    assert html_response(conn, 200) =~ "Phoenix GCP Deployer"
  end
end
