defmodule VacancyCollector.Sources.Arbeitnow do
  @moduledoc """
  Arbeitnow job board API: https://www.arbeitnow.com/blog/job-board-api

  One page holds 300 vacancies, which is about two days, so the first page is
  enough for a fetch every six hours.
  """

  @behaviour VacancyCollector.Source

  alias VacancyCollector.{Source, Text, Timestamp}

  @impl true
  def id, do: "arbeitnow"

  @impl true
  def name, do: "Arbeitnow"

  @impl true
  def homepage, do: "https://www.arbeitnow.com"

  @impl true
  def pages, do: [%{url: "https://www.arbeitnow.com/api/job-board-api", params: []}]

  @impl true
  def parse(body) do
    case Source.decode_json(body) do
      {:ok, %{"data" => jobs}} when is_list(jobs) -> Source.collect(jobs, &attrs/1)
      {:ok, _} -> {:error, :unexpected_format}
      error -> error
    end
  end

  defp attrs(job) do
    %{
      source: id(),
      external_id: job["slug"],
      url: job["url"],
      title: job["title"],
      company: job["company_name"],
      location: job["location"],
      description: unescape(job["description"]),
      remote: job["remote"],
      tags: job["tags"],
      published_at: Timestamp.parse(job["created_at"])
    }
  end

  # The description is escaped twice: the JSON holds "&lt;p&gt;" instead of "<p>".
  # Without this step the tags would end up in the text.
  defp unescape(text) when is_binary(text), do: Text.unescape(text)
  defp unescape(_), do: nil
end
