defmodule VacancyCollectorWeb.Router do
  use VacancyCollectorWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
    plug :fetch_query_params
  end

  scope "/", VacancyCollectorWeb do
    get "/health", HealthController, :show
  end

  scope "/api/v1", VacancyCollectorWeb do
    pipe_through :api

    get "/vacancies", VacancyController, :index
    get "/vacancies/:id", VacancyController, :show
    get "/sources", SourceController, :index
  end
end
