defmodule VacancyCollector.Vacancies do
  @moduledoc "Reading vacancies for the API."

  import Ecto.Query

  alias VacancyCollector.{FetchRun, Posting, Repo, Vacancy}

  @type page :: %{vacancies: [Vacancy.t()], has_more: boolean()}

  @doc """
  Returns one page of open vacancies.

  Pages go by id, not by offset: with an offset, rows added between two requests
  shift the pages, and the client sees some vacancies twice and misses others.

    * `after: id` - what appeared since the last visit, oldest first;
    * `before: id` - going back in history, newest first;
    * neither - the newest page.

  Other filters: `:q`, `:source`, `:tag`, `:remote`. `:limit` is required.
  """
  @spec list(map()) :: page()
  def list(%{limit: limit} = filters) do
    rows =
      from(v in Vacancy, as: :vacancy, where: is_nil(v.closed_at))
      |> filter(filters)
      |> paginate(filters)
      # One extra row tells whether there is a next page.
      |> limit(^(limit + 1))
      |> Repo.all()

    {vacancies, rest} = Enum.split(rows, limit)
    %{vacancies: preload_postings(vacancies), has_more: rest != []}
  end

  @doc "Finds a vacancy, open or closed."
  @spec fetch(integer()) :: {:ok, Vacancy.t()} | {:error, :not_found}
  def fetch(id) do
    case Repo.get(Vacancy, id) do
      nil -> {:error, :not_found}
      vacancy -> {:ok, preload_postings(vacancy)}
    end
  end

  @doc "The last fetch of every source, by source id."
  @spec last_runs() :: %{String.t() => FetchRun.t()}
  def last_runs do
    from(r in FetchRun, distinct: r.source, order_by: [asc: r.source, desc: r.id])
    |> Repo.all()
    |> Map.new(&{&1.source, &1})
  end

  @doc "Closes vacancies not seen for `:stale_after_days`. Returns their number."
  @spec close_stale(DateTime.t()) :: non_neg_integer()
  def close_stale(now \\ DateTime.utc_now()) do
    days = Application.fetch_env!(:vacancy_collector, :stale_after_days)
    border = DateTime.add(now, -days, :day)

    {count, _} =
      from(v in Vacancy, where: is_nil(v.closed_at) and v.last_seen_at < ^border)
      |> Repo.update_all(set: [closed_at: now, updated_at: now])

    count
  end

  defp preload_postings(vacancies) do
    Repo.preload(vacancies, postings: from(p in Posting, order_by: p.id))
  end

  defp paginate(query, %{after: id}) when is_integer(id),
    do: from(v in query, where: v.id > ^id, order_by: [asc: v.id])

  defp paginate(query, %{before: id}) when is_integer(id),
    do: from(v in query, where: v.id < ^id, order_by: [desc: v.id])

  defp paginate(query, _), do: from(v in query, order_by: [desc: v.id])

  defp filter(query, filters), do: Enum.reduce(filters, query, &filter_by/2)

  defp filter_by({:remote, remote}, query) when is_boolean(remote),
    do: from(v in query, where: v.remote == ^remote)

  defp filter_by({:tag, tag}, query) when is_binary(tag),
    do: from(v in query, where: fragment("? @> ?", v.tags, ^[String.downcase(tag)]))

  defp filter_by({:source, source}, query) when is_binary(source) do
    from(v in query,
      where:
        exists(
          from(p in Posting,
            where: p.vacancy_id == parent_as(:vacancy).id and p.source == ^source
          )
        )
    )
  end

  # Every word must be found in the title, the company name or among the tags.
  defp filter_by({:q, q}, query) when is_binary(q) do
    q
    |> String.downcase()
    |> String.split()
    |> Enum.reduce(query, fn word, query ->
      pattern = "%" <> escape_like(word) <> "%"

      from(v in query,
        where:
          fragment("(? || ' ' || ?) ILIKE ?", v.title, v.company, ^pattern) or
            fragment("? @> ?", v.tags, ^[word])
      )
    end)
  end

  defp filter_by(_, query), do: query

  defp escape_like(word), do: String.replace(word, ["\\", "%", "_"], &("\\" <> &1))
end
