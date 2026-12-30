defmodule VacancyCollectorWeb.HTTPTest do
  # `Phoenix.ConnTest` calls the endpoint as a function and parses the query
  # string itself. So it did not notice that the router never parsed it and that
  # all filters were ignored on a running server. This test uses a real socket.
  use VacancyCollectorWeb.ConnCase, async: false

  setup do
    server =
      start_supervised!({Bandit, plug: @endpoint, port: 0, ip: :loopback, startup_log: false})

    {:ok, {_address, port}} = ThousandIsland.listener_info(server)
    %{url: "http://localhost:#{port}/api/v1/vacancies"}
  end

  test "filters and pages work over HTTP", %{url: url} do
    for n <- 1..3, do: insert_vacancy(title: "Job #{n}")
    insert_vacancy(title: "Повар")

    assert %{status: 200, body: body} = Req.get!(url, params: [after: 0, limit: 1])
    assert [%{"title" => "Job 1"}] = body["data"]
    assert body["meta"]["has_more"]

    assert %{body: %{"data" => [%{"title" => "Повар"}]}} = Req.get!(url, params: [q: "повар"])
    assert %{status: 422} = Req.get!(url, params: [limit: 0])
  end

  test "a browser gets JSON as well", %{url: url} do
    accept = "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"
    assert %{status: 200, body: %{"data" => []}} = Req.get!(url, headers: [accept: accept])
  end

  test "broken encoding is the client's error", %{url: url} do
    assert %{status: 400} = Req.get!(url <> "?q=%FF")
    assert %{status: 422} = Req.get!(url <> "?q=%00")
  end
end
