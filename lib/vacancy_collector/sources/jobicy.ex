defmodule VacancyCollector.Sources.Jobicy do
  @moduledoc """
  Jobicy API: https://jobicy.com/jobs-rss-feed
  """

  @behaviour VacancyCollector.Source

  alias VacancyCollector.{Source, Timestamp}

  @impl true
  def id, do: "jobicy"

  @impl true
  def name, do: "Jobicy"

  @impl true
  def homepage, do: "https://jobicy.com"

  @impl true
  def pages, do: [%{url: "https://jobicy.com/api/jobs", params: [count: 100]}]

  @impl true
  def parse(body) do
    case Source.decode_json(body) do
      {:ok, %{"jobs" => jobs}} when is_list(jobs) -> Source.collect(jobs, &attrs/1)
      {:ok, _} -> {:error, :unexpected_format}
      error -> error
    end
  end

  defp attrs(job) do
    %{
      source: id(),
      external_id: job["id"],
      url: job["url"],
      title: job["jobTitle"],
      company: job["companyName"],
      location: job["jobGeo"],
      description: job["jobDescription"] || job["jobExcerpt"],
      remote: true,
      tags: List.wrap(job["jobIndustry"]),
      salary_min: job["salaryMin"],
      salary_max: job["salaryMax"],
      salary_currency: job["salaryCurrency"],
      salary_period: job["salaryPeriod"],
      published_at: Timestamp.parse(job["pubDate"])
    }
  end
end
