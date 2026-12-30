defmodule VacancyCollector.Workers.FetchSource do
  @moduledoc """
  Reads one source on schedule. Every source has its own job, so a broken one
  does not hold up the others.
  """

  use Oban.Worker,
    queue: :sources,
    max_attempts: 3,
    unique: [period: :infinity, states: :incomplete]

  alias VacancyCollector.{Collector, Sources}

  @impl true
  def perform(%Oban.Job{args: %{"source" => id}}) do
    with {:ok, source} <- Sources.get(id),
         {:ok, _run} <- Collector.run(source) do
      :ok
    else
      {:error, :unknown_source} -> {:cancel, "unknown source #{inspect(id)}"}
      {:error, run} -> {:error, run.error}
    end
  end

  # 5 and 25 minutes: long enough for a site to come back.
  @impl true
  def backoff(%Oban.Job{attempt: attempt}), do: 60 * Integer.pow(5, attempt)

  @impl true
  def timeout(_job), do: :timer.minutes(3)
end
