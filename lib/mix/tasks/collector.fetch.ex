defmodule Mix.Tasks.Collector.Fetch do
  @shortdoc "Reads the vacancy sources right now"

  @moduledoc """
  Reads the sources without waiting for the schedule.

      mix collector.fetch               # all sources
      mix collector.fetch habr_career   # only the named ones
  """

  use Mix.Task

  alias VacancyCollector.{Collector, Sources}

  @requirements ["app.start"]

  @impl true
  def run(args) do
    # The result is printed below, SQL in the console would only hide it.
    Logger.configure(level: :warning)

    for source <- select(args) do
      {_, run} = Collector.run(source)

      Mix.shell().info(
        "#{String.pad_trailing(run.source, 18)} #{String.pad_trailing(run.status, 8)} " <>
          "read #{run.fetched}, new vacancies #{run.new_vacancies}, " <>
          "duplicates #{run.new_postings - run.new_vacancies}#{run.error && ", " <> run.error}"
      )
    end
  end

  defp select([]), do: Sources.all()

  defp select(ids) do
    Enum.map(ids, fn id ->
      case Sources.get(id) do
        {:ok, source} -> source
        _ -> Mix.raise("Unknown source #{id}. Known: #{Enum.join(Sources.ids(), ", ")}")
      end
    end)
  end
end
