defmodule VacancyCollector.Ingest do
  @moduledoc """
  Saves listings and merges duplicates.

  For every listing there are three cases:

    1. The board has shown this advert before: only `last_seen_at` moves.
    2. The advert is new, but the same vacancy is already known from another
       board: a posting is added to the existing vacancy.
    3. Both are new: a vacancy and its posting are created.

  ## Why there is a lock

  API clients poll with "give me everything after id 120". Ids come from a
  sequence, which hands them out before the commit. Without a lock two parallel
  fetches could take ids 121 and 122 and commit 122 first; a client that reads
  at that moment moves its cursor to 122 and never sees 121.

  The advisory lock lets one fetch write at a time, so ids become visible in the
  same order in which they were given out. It is released on commit or rollback.
  Writes take milliseconds a few times a day, so nobody waits long.
  """

  import Ecto.Query

  alias VacancyCollector.{Fingerprint, Listing, Posting, Repo, Vacancy}

  # Any constant works, it only has to be the same everywhere.
  @lock 7_261_530

  # Postgres allows 65 535 parameters in one statement.
  @chunk 1_000

  @salary [:salary_min, :salary_max, :salary_currency, :salary_period, :salary_text]

  @type stats :: %{new_vacancies: non_neg_integer(), new_postings: non_neg_integer()}

  @doc "Saves listings of one source in a single transaction."
  @spec run(String.t(), [Listing.t()], DateTime.t()) :: {:ok, stats()} | {:error, term()}
  def run(source, listings, now \\ DateTime.utc_now()) do
    listings = Enum.uniq_by(listings, & &1.external_id)

    Repo.transaction(fn ->
      Repo.query!("SELECT pg_advisory_xact_lock($1)", [@lock])

      known = known_postings(source, listings)
      {seen, new} = Enum.split_with(listings, &is_map_key(known, &1.external_id))

      touch_known(Enum.map(seen, &known[&1.external_id]), now)
      {vacancy_ids, new_vacancies} = find_or_create_vacancies(new, now)
      new_postings = insert_postings(new, vacancy_ids, now)
      fill_gaps(new, vacancy_ids)

      %{new_vacancies: new_vacancies, new_postings: new_postings}
    end)
  end

  # Adverts of closed vacancies are not "known": if the board shows one again, it
  # goes through the whole path and appears in the feed as a new vacancy.
  defp known_postings(source, listings) do
    ids = Enum.map(listings, & &1.external_id)

    from(p in Posting,
      join: v in assoc(p, :vacancy),
      where: p.source == ^source and p.external_id in ^ids and is_nil(v.closed_at),
      select: {p.external_id, %{posting_id: p.id, vacancy_id: p.vacancy_id}}
    )
    |> Repo.all()
    |> Map.new()
  end

  defp touch_known(known, now) do
    posting_ids = Enum.map(known, & &1.posting_id)
    Repo.update_all(from(p in Posting, where: p.id in ^posting_ids), set: [last_seen_at: now])
    touch_vacancies(Enum.map(known, & &1.vacancy_id), now)
  end

  defp touch_vacancies(ids, now) do
    Repo.update_all(from(v in Vacancy, where: v.id in ^ids), set: [last_seen_at: now])
  end

  # Returns ids by fingerprint and the number of vacancies created.
  defp find_or_create_vacancies(listings, now) do
    by_fingerprint =
      listings
      |> Enum.sort_by(&published_unix/1)
      |> Enum.uniq_by(&fingerprint/1)
      |> Enum.map(&{fingerprint(&1), &1})

    fingerprints = Enum.map(by_fingerprint, &elem(&1, 0))

    existing =
      from(v in Vacancy,
        where: v.fingerprint in ^fingerprints and is_nil(v.closed_at),
        select: {v.fingerprint, v.id}
      )
      |> Repo.all()
      |> Map.new()

    touch_vacancies(Map.values(existing), now)

    created =
      by_fingerprint
      |> Enum.reject(fn {fingerprint, _} -> is_map_key(existing, fingerprint) end)
      |> Enum.map(fn {fingerprint, listing} -> vacancy_row(fingerprint, listing, now) end)
      |> insert_all(Vacancy, returning: [:id, :fingerprint])
      |> Map.new(&{&1.fingerprint, &1.id})

    {Map.merge(existing, created), map_size(created)}
  end

  defp insert_postings(listings, vacancy_ids, now) do
    # The conflict is an advert of a closed vacancy, see `known_postings/2`.
    listings
    |> Enum.map(&posting_row(&1, vacancy_ids[fingerprint(&1)], now))
    |> insert_all(Posting,
      on_conflict:
        {:replace, [:vacancy_id, :url, :location, :published_at, :last_seen_at, :updated_at]},
      conflict_target: [:source, :external_id],
      returning: [:id]
    )
    |> length()
  end

  # Boards know different things about one vacancy: only one of them may name the
  # salary or say that the work is remote. What is already filled is not touched.
  defp fill_gaps(listings, vacancy_ids) do
    remote_ids = for %{remote: true} = listing <- listings, do: vacancy_ids[fingerprint(listing)]

    Repo.update_all(from(v in Vacancy, where: v.id in ^remote_ids and not v.remote),
      set: [remote: true]
    )

    for listing <- listings, listing.salary_min || listing.salary_max || listing.salary_text do
      from(v in Vacancy,
        where: v.id == ^vacancy_ids[fingerprint(listing)],
        where: is_nil(v.salary_min) and is_nil(v.salary_max) and is_nil(v.salary_text)
      )
      |> Repo.update_all(set: listing |> Map.take(@salary) |> Map.to_list())
    end
  end

  defp insert_all(rows, schema, opts) do
    rows
    |> Enum.chunk_every(@chunk)
    |> Enum.flat_map(fn chunk ->
      {_count, inserted} = Repo.insert_all(schema, chunk, opts)
      inserted
    end)
  end

  defp vacancy_row(fingerprint, %Listing{} = listing, now) do
    listing
    |> Map.take([
      :title,
      :company,
      :location,
      :description,
      :remote,
      :tags,
      :published_at | @salary
    ])
    |> Map.merge(%{
      fingerprint: fingerprint,
      last_seen_at: now,
      inserted_at: now,
      updated_at: now
    })
  end

  defp posting_row(%Listing{} = listing, vacancy_id, now) do
    listing
    |> Map.take([:source, :external_id, :url, :location, :published_at])
    |> Map.merge(%{
      vacancy_id: vacancy_id,
      last_seen_at: now,
      inserted_at: now,
      updated_at: now
    })
  end

  defp fingerprint(listing), do: Fingerprint.compute(listing.company, listing.title)

  # Older vacancies get smaller ids; undated ones go first.
  defp published_unix(%{published_at: nil}), do: 0
  defp published_unix(%{published_at: published_at}), do: DateTime.to_unix(published_at)
end
