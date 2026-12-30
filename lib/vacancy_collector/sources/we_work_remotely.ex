defmodule VacancyCollector.Sources.WeWorkRemotely do
  @moduledoc """
  We Work Remotely RSS: https://weworkremotely.com/remote-job-rss-feed

  The company is not a separate field, the title looks like "Company: Position".
  """

  @behaviour VacancyCollector.Source

  alias VacancyCollector.{RSS, Source, Timestamp}

  @impl true
  def id, do: "we_work_remotely"

  @impl true
  def name, do: "We Work Remotely"

  @impl true
  def homepage, do: "https://weworkremotely.com"

  @impl true
  def pages, do: [%{url: "https://weworkremotely.com/remote-jobs.rss", params: []}]

  @impl true
  def parse(body) do
    with {:ok, items} <- RSS.items(body), do: Source.collect(items, &attrs/1)
  end

  defp attrs(item) do
    {company, title} = split_title(first(item, "title"))

    %{
      source: id(),
      external_id: first(item, "guid"),
      url: first(item, "link"),
      title: title,
      company: company,
      location: first(item, "region"),
      description: first(item, "description"),
      remote: true,
      tags: Map.get(item, "category", []),
      published_at: Timestamp.parse(first(item, "pubDate"))
    }
  end

  defp first(item, tag), do: item |> Map.get(tag, [""]) |> hd()

  # Without a company the listing cannot be deduplicated, so it is skipped later
  # by `Listing.new/1`.
  defp split_title(text) do
    case String.split(text, ": ", parts: 2) do
      [company, title] -> {company, title}
      _ -> {nil, text}
    end
  end
end
