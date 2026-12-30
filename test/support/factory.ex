defmodule VacancyCollector.Factory do
  @moduledoc "Test data."

  alias VacancyCollector.{Ingest, Listing, Repo, Vacancy}

  @doc "A valid listing. The id is unique unless it is given."
  def listing(attrs \\ %{}) do
    id = System.unique_integer([:positive])

    {:ok, listing} =
      %{
        source: "remotive",
        external_id: id,
        url: "https://example.com/jobs/#{id}",
        title: "Developer #{id}",
        company: "Acme",
        published_at: ~U[2026-12-28 10:00:00Z]
      }
      |> Map.merge(Map.new(attrs))
      |> Listing.new()

    listing
  end

  @doc "Saves one listing the way a real fetch does and returns its vacancy."
  def insert_vacancy(attrs \\ %{}) do
    listing = listing(attrs)
    {:ok, _} = Ingest.run(listing.source, [listing])

    posting =
      Repo.get_by!(VacancyCollector.Posting,
        source: listing.source,
        external_id: listing.external_id
      )

    Repo.get!(Vacancy, posting.vacancy_id)
  end
end
