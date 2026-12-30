defmodule VacancyCollectorWeb.HealthController do
  use VacancyCollectorWeb, :controller

  alias VacancyCollector.Repo

  def show(conn, _params) do
    case Repo.query("SELECT 1", [], timeout: 2_000) do
      {:ok, _} -> json(conn, %{status: "ok"})
      {:error, _} -> conn |> put_status(503) |> json(%{status: "database unavailable"})
    end
  end
end
