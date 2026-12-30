defmodule VacancyCollector.Workers.CloseStale do
  @moduledoc "Closes vacancies that no board has shown for a long time."

  use Oban.Worker, queue: :maintenance, max_attempts: 3

  alias VacancyCollector.Vacancies

  @impl true
  def perform(_job) do
    {:ok, Vacancies.close_stale()}
  end
end
