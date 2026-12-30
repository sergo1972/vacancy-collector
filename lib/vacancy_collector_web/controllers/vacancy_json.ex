defmodule VacancyCollectorWeb.VacancyJSON do
  alias VacancyCollector.{Posting, Vacancy}

  @excerpt 300

  def index(%{page: page, filters: filters}) do
    ids = Enum.map(page.vacancies, & &1.id)

    %{
      data: Enum.map(page.vacancies, &summary/1),
      meta: %{
        count: length(ids),
        has_more: page.has_more,
        # An empty answer keeps the client's cursor where it was.
        after: Enum.max(ids, fn -> filters[:after] end),
        before: Enum.min(ids, fn -> filters[:before] end)
      }
    }
  end

  def show(%{vacancy: vacancy}) do
    %{
      data:
        vacancy
        |> summary()
        |> Map.delete(:excerpt)
        |> Map.merge(%{description: vacancy.description, closed_at: vacancy.closed_at})
    }
  end

  defp summary(%Vacancy{} = vacancy) do
    %{
      id: vacancy.id,
      title: vacancy.title,
      company: vacancy.company,
      location: vacancy.location,
      remote: vacancy.remote,
      salary: salary(vacancy),
      tags: vacancy.tags,
      excerpt: excerpt(vacancy.description),
      published_at: vacancy.published_at,
      found_at: vacancy.inserted_at,
      postings: Enum.map(vacancy.postings, &posting/1)
    }
  end

  defp posting(%Posting{} = posting) do
    Map.take(posting, [:source, :url, :location, :published_at])
  end

  defp salary(%{salary_min: nil, salary_max: nil, salary_text: nil}), do: nil

  defp salary(vacancy) do
    %{
      min: vacancy.salary_min,
      max: vacancy.salary_max,
      currency: vacancy.salary_currency,
      period: vacancy.salary_period,
      text: vacancy.salary_text
    }
  end

  defp excerpt(nil), do: nil

  defp excerpt(text) do
    if String.length(text) > @excerpt,
      do: String.slice(text, 0, @excerpt) <> "…",
      else: text
  end
end
