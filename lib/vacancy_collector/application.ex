defmodule VacancyCollector.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      VacancyCollector.Repo,
      {Oban, Application.fetch_env!(:vacancy_collector, Oban)},
      VacancyCollectorWeb.Endpoint
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: VacancyCollector.Supervisor)
  end

  @impl true
  def config_change(changed, _new, removed) do
    VacancyCollectorWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
