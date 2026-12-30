defmodule VacancyCollectorWeb.SourceJSON do
  def index(%{sources: sources, runs: runs}) do
    %{data: Enum.map(sources, &source(&1, runs[&1.id()]))}
  end

  defp source(module, run) do
    %{
      id: module.id(),
      name: module.name(),
      homepage: module.homepage(),
      last_run: run && last_run(run)
    }
  end

  # The error text stays in the logs and in the table: it may contain internals.
  defp last_run(run) do
    %{
      status: run.status,
      at: run.inserted_at,
      fetched: run.fetched,
      skipped: run.skipped,
      new_vacancies: run.new_vacancies
    }
  end
end
