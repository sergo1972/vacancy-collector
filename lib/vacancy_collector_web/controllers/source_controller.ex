defmodule VacancyCollectorWeb.SourceController do
  use VacancyCollectorWeb, :controller

  alias VacancyCollector.{Sources, Vacancies}

  def index(conn, _params) do
    render(conn, :index, sources: Sources.all(), runs: Vacancies.last_runs())
  end
end
