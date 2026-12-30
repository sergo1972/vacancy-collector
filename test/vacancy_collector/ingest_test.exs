defmodule VacancyCollector.IngestTest do
  use VacancyCollector.DataCase, async: true

  alias VacancyCollector.{Ingest, Posting, Vacancies, Vacancy}

  @day1 ~U[2026-12-01 00:00:00.000000Z]
  @day2 ~U[2026-12-02 00:00:00.000000Z]

  test "saves a new vacancy with its posting" do
    listing = listing(title: "Elixir Developer", tags: ["OTP"], salary_min: 100, remote: true)

    assert Ingest.run("remotive", [listing], @day1) ==
             {:ok, %{new_vacancies: 1, new_postings: 1}}

    assert [%Vacancy{title: "Elixir Developer", tags: ["otp"], salary_min: 100, remote: true}] =
             Repo.all(Vacancy)

    assert [%Posting{source: "remotive", url: url}] = Repo.all(Posting)
    assert url == listing.url
  end

  test "reading the same feed again adds nothing and moves last_seen_at" do
    listings = [listing(), listing()]
    {:ok, _} = Ingest.run("remotive", listings, @day1)

    assert Ingest.run("remotive", listings, @day2) ==
             {:ok, %{new_vacancies: 0, new_postings: 0}}

    assert Repo.all(from v in Vacancy, select: v.last_seen_at) == [@day2, @day2]
    assert Repo.all(from p in Posting, select: p.last_seen_at) == [@day2, @day2]
  end

  test "the same vacancy on another board becomes a second posting" do
    first = listing(source: "remotive", company: "Acme GmbH", title: "Senior Backend Engineer")
    second = listing(source: "jobicy", company: "ACME", title: "Sr. Back-end Engineer (Remote)")

    {:ok, _} = Ingest.run("remotive", [first], @day1)
    assert Ingest.run("jobicy", [second], @day2) == {:ok, %{new_vacancies: 0, new_postings: 1}}

    assert [vacancy] = Vacancy |> Repo.all() |> Repo.preload(:postings)
    assert vacancy.company == "Acme GmbH"
    assert vacancy.last_seen_at == @day2
    assert vacancy.postings |> Enum.map(& &1.source) |> Enum.sort() == ["jobicy", "remotive"]
  end

  test "a second board fills in the salary and the remote flag, but does not overwrite" do
    title = "Data Engineer"
    first = listing(title: title, location: "Berlin")
    second = listing(source: "jobicy", title: title, remote: true, salary_min: 100)
    third = listing(source: "remote_ok", title: title, location: "Paris", salary_min: 999)

    for listing <- [first, second, third], do: Ingest.run(listing.source, [listing])

    assert [%{remote: true, salary_min: 100, location: "Berlin"}] = Repo.all(Vacancy)
  end

  test "one job in several cities within a single feed is one vacancy" do
    listings =
      for city <- ["Berlin", "Munich"], do: listing(title: "QA Engineer", location: city)

    assert Ingest.run("arbeitnow", Enum.map(listings, &%{&1 | source: "arbeitnow"})) ==
             {:ok, %{new_vacancies: 1, new_postings: 2}}
  end

  test "an advert repeated inside one feed is saved once" do
    listing = listing()
    assert {:ok, %{new_postings: 1}} = Ingest.run("remotive", [listing, listing])
  end

  test "older vacancies get smaller ids" do
    new = listing(title: "New", published_at: ~U[2026-12-20 00:00:00Z])
    old = listing(title: "Old", published_at: ~U[2026-12-10 00:00:00Z])
    undated = listing(title: "Undated", published_at: nil)

    {:ok, _} = Ingest.run("remotive", [new, old, undated])

    assert Repo.all(from v in Vacancy, order_by: v.id, select: v.title) ==
             ["Undated", "Old", "New"]
  end

  test "a closed vacancy that is posted again comes back as a new one" do
    listing = listing()
    {:ok, _} = Ingest.run("remotive", [listing], @day1)
    [old] = Repo.all(Vacancy)

    later = DateTime.add(@day1, 40, :day)
    assert Vacancies.close_stale(later) == 1

    assert {:ok, %{new_vacancies: 1}} = Ingest.run("remotive", [listing], later)

    assert [reopened] = Repo.all(from v in Vacancy, where: is_nil(v.closed_at))
    assert reopened.id > old.id
    assert [%Posting{vacancy_id: vacancy_id}] = Repo.all(Posting)
    assert vacancy_id == reopened.id
  end

  test "an empty list is fine" do
    assert Ingest.run("remotive", []) == {:ok, %{new_vacancies: 0, new_postings: 0}}
  end
end
