defmodule VacancyCollectorWeb.VacancyController do
  use VacancyCollectorWeb, :controller

  alias VacancyCollector.Vacancies
  alias VacancyCollectorWeb.{FallbackController, VacancyParams}

  action_fallback FallbackController

  def index(conn, params) do
    with {:ok, filters} <- VacancyParams.parse(params) do
      page = Vacancies.list(filters)
      render(conn, :index, page: page, filters: filters)
    end
  end

  def show(conn, %{"id" => id}) do
    with {:ok, id} <- parse_id(id),
         {:ok, vacancy} <- Vacancies.fetch(id) do
      render(conn, :show, vacancy: vacancy)
    end
  end

  defp parse_id(id) do
    case Integer.parse(id) do
      {id, ""} when id in 1..9_223_372_036_854_775_807 -> {:ok, id}
      _ -> {:error, :not_found}
    end
  end
end
