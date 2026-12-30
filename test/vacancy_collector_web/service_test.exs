defmodule VacancyCollectorWeb.ServiceTest do
  use VacancyCollectorWeb.ConnCase, async: true

  alias VacancyCollector.{FetchRun, Sources}

  test "GET /health", %{conn: conn} do
    assert conn |> get("/health") |> json_response(200) == %{"status" => "ok"}
  end

  test "GET /api/v1/sources shows the last run of each source", %{conn: conn} do
    Repo.insert!(%FetchRun{source: "jobicy", status: "ok", fetched: 10})
    Repo.insert!(%FetchRun{source: "jobicy", status: "failed", error: "secret detail"})

    response = conn |> get("/api/v1/sources") |> json_response(200)
    assert Enum.map(response["data"], & &1["id"]) == Sources.ids()

    jobicy = Enum.find(response["data"], &(&1["id"] == "jobicy"))
    assert jobicy["last_run"]["status"] == "failed"
    refute inspect(response) =~ "secret detail"

    assert Enum.find(response["data"], &(&1["id"] == "remotive"))["last_run"] == nil
  end

  test "unknown path is JSON 404", %{conn: conn} do
    assert conn |> get("/nope") |> json_response(404) == %{"errors" => %{"detail" => "Not Found"}}
  end
end
