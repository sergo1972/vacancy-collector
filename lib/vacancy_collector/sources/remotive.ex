defmodule VacancyCollector.Sources.Remotive do
  @moduledoc """
  Remotive public API: https://github.com/remotive-com/remote-jobs-api

  The terms ask for a link back to Remotive and at most four requests a day.
  """

  @behaviour VacancyCollector.Source

  alias VacancyCollector.{Source, Timestamp}

  @impl true
  def id, do: "remotive"

  @impl true
  def name, do: "Remotive"

  @impl true
  def homepage, do: "https://remotive.com"

  @impl true
  def pages, do: [%{url: "https://remotive.com/api/remote-jobs", params: []}]

  @impl true
  def parse(body) do
    case Source.decode_json(body) do
      {:ok, %{"jobs" => jobs}} when is_list(jobs) -> Source.collect(jobs, &attrs/1)
      {:ok, _} -> {:error, :unexpected_format}
      error -> error
    end
  end

  # Salary is free text here ("$120k - $150k", "competitive"), so it is kept as
  # text and not guessed into numbers.
  defp attrs(job) do
    %{
      source: id(),
      external_id: job["id"],
      url: job["url"],
      title: job["title"],
      company: job["company_name"],
      location: job["candidate_required_location"],
      description: job["description"],
      remote: true,
      tags: job["tags"],
      salary_text: job["salary"],
      published_at: Timestamp.parse(job["publication_date"])
    }
  end
end
