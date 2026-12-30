defmodule VacancyCollector.Collector do
  @moduledoc "Reads one source from start to finish: download, parse, save, write the result down."

  require Logger

  alias VacancyCollector.{FetchRun, HTTP, Ingest, Repo}

  @doc """
  Returns `{:ok, run}` when at least the first page was saved, otherwise
  `{:error, run}`. The run is stored in both cases.
  """
  @spec run(module()) :: {:ok, FetchRun.t()} | {:error, FetchRun.t()}
  def run(source) do
    started = System.monotonic_time(:millisecond)
    {listings, skipped, page_error} = read_pages(source)

    result =
      case {listings, page_error} do
        {[], nil} -> failed("no readable vacancies in the response", skipped)
        {[], error} -> failed(error, skipped)
        {listings, error} -> save(source, listings, skipped, error)
      end

    run =
      Repo.insert!(%FetchRun{
        source: source.id(),
        status: result.status,
        fetched: length(listings),
        skipped: skipped,
        new_vacancies: result.new_vacancies,
        new_postings: result.new_postings,
        error: result.error,
        duration_ms: System.monotonic_time(:millisecond) - started
      })

    log(run)
    if run.status == "failed", do: {:error, run}, else: {:ok, run}
  end

  # Stops at the first page that fails and keeps what was read before it.
  defp read_pages(source) do
    Enum.reduce_while(source.pages(), {[], 0, nil}, fn page, {listings, skipped, nil} ->
      with {:ok, body} <- HTTP.get(page),
           {:ok, new, bad} <- source.parse(body) do
        {:cont, {listings ++ new, skipped + bad, nil}}
      else
        {:error, reason} -> {:halt, {listings, skipped, reason}}
      end
    end)
  end

  defp save(source, listings, skipped, page_error) do
    case Ingest.run(source.id(), listings) do
      {:ok, stats} ->
        status = if page_error, do: "partial", else: "ok"
        Map.merge(stats, %{status: status, error: describe(page_error)})

      {:error, reason} ->
        failed(reason, skipped)
    end
  end

  defp failed(reason, skipped) do
    error = describe(reason)
    error = if skipped > 0, do: "#{error} (skipped #{skipped})", else: error
    %{status: "failed", error: error, new_vacancies: 0, new_postings: 0}
  end

  defp describe(nil), do: nil
  defp describe(reason) when is_binary(reason), do: String.slice(reason, 0, 500)
  defp describe(reason), do: reason |> inspect() |> String.slice(0, 500)

  defp log(%FetchRun{status: "ok"} = run) do
    Logger.info(
      "#{run.source}: read #{run.fetched}, new vacancies #{run.new_vacancies}, " <>
        "new postings #{run.new_postings}, skipped #{run.skipped}"
    )
  end

  defp log(run), do: Logger.warning("#{run.source}: #{run.status}, #{run.error}")
end
