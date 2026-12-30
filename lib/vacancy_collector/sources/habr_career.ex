defmodule VacancyCollector.Sources.HabrCareer do
  @moduledoc """
  Habr Career RSS: https://career.habr.com/vacancies/rss

  The feed has no separate fields for city and salary. Both live in the title:

      Требуется «Системный аналитик» (Ташкент, от 230 000 до 260 000 ₽)
  """

  @behaviour VacancyCollector.Source

  alias VacancyCollector.{RSS, Source, Timestamp}

  @feed "https://career.habr.com/vacancies/rss"
  @pages 3

  @impl true
  def id, do: "habr_career"

  @impl true
  def name, do: "Хабр Карьера"

  @impl true
  def homepage, do: "https://career.habr.com"

  @impl true
  def pages, do: for(page <- 1..@pages, do: %{url: @feed, params: [page: page]})

  @impl true
  def parse(body) do
    with {:ok, items} <- RSS.items(body), do: Source.collect(items, &attrs/1)
  end

  defp attrs(item) do
    {title, details} = split_title(first(item, "title"))
    {location, salary_text} = split_details(details)
    {min, max, currency} = salary(salary_text)
    description = first(item, "description")

    %{
      source: id(),
      external_id: first(item, "guid"),
      url: first(item, "link"),
      title: title,
      company: first(item, "author"),
      location: location,
      description: description,
      remote: String.contains?(description, "Можно удалённо"),
      tags: skills(description),
      salary_min: min,
      salary_max: max,
      salary_currency: currency,
      salary_period: if(currency, do: "month"),
      salary_text: salary_text,
      published_at: Timestamp.parse(first(item, "pubDate"))
    }
  end

  defp first(item, tag), do: item |> Map.get(tag, [""]) |> hd()

  # The title itself may contain quotes and brackets, so the match is greedy up
  # to the last closing quote.
  defp split_title(text) do
    case Regex.run(~r/^Требуется «(.+)»\s*(?:\((.+)\))?$/su, text) do
      [_, title] -> {title, ""}
      [_, title, details] -> {title, details}
      nil -> {text, ""}
    end
  end

  defp split_details(details) do
    {salary, location} =
      details
      |> String.split(", ")
      |> Enum.split_with(&(&1 =~ ~r/^(?:от|до)\s+\d/u))

    {Enum.join(location, ", "), Enum.join(salary, ", ")}
  end

  defp salary(text) do
    {amount(~r/от\s+([\d\s]+)/u, text), amount(~r/до\s+([\d\s]+)/u, text), currency(text)}
  end

  defp amount(pattern, text) do
    with [_, digits] <- Regex.run(pattern, text) do
      digits |> String.replace(~r/\D/u, "") |> String.to_integer()
    end
  end

  defp currency(text) do
    cond do
      text =~ "₽" -> "RUB"
      text =~ "$" -> "USD"
      text =~ "€" -> "EUR"
      true -> nil
    end
  end

  defp skills(description) do
    case String.split(description, "Требуемые навыки: ", parts: 2) do
      [_, skills] ->
        skills
        |> String.trim_trailing(".")
        |> String.split(", ")
        |> Enum.map(&String.trim_leading(&1, "#"))

      _ ->
        []
    end
  end
end
