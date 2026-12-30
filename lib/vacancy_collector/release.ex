defmodule VacancyCollector.Release do
  @moduledoc """
  Tasks for a release, where Mix is not available.
  """

  alias VacancyCollector.Sources
  alias VacancyCollector.Workers.FetchSource

  @app :vacancy_collector

  @doc """
  Updates the database schema. Runs before the start of the application:

      bin/vacancy_collector eval "VacancyCollector.Release.migrate()"
  """
  def migrate do
    Application.ensure_loaded(@app)

    for repo <- Application.fetch_env!(@app, :ecto_repos) do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  @doc """
  Puts all sources in the queue without waiting for the schedule. Needs a running
  application:

      bin/vacancy_collector rpc "VacancyCollector.Release.fetch_all()"
  """
  def fetch_all do
    for id <- Sources.ids(), do: %{source: id} |> FetchSource.new() |> Oban.insert!()
    :ok
  end
end
