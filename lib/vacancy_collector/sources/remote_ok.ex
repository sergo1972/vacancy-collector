defmodule VacancyCollector.Sources.RemoteOK do
  @moduledoc """
  Remote OK API: https://remoteok.com/api

  The first element of the array is not a vacancy but the terms of use. They ask
  for a direct link back to the vacancy on Remote OK, which the API returns as
  `url` of the posting.
  """

  @behaviour VacancyCollector.Source

  alias VacancyCollector.{Source, Timestamp}

  @impl true
  def id, do: "remote_ok"

  @impl true
  def name, do: "Remote OK"

  @impl true
  def homepage, do: "https://remoteok.com"

  @impl true
  def pages, do: [%{url: "https://remoteok.com/api", params: []}]

  @impl true
  def parse(body) do
    case Source.decode_json(body) do
      {:ok, items} when is_list(items) ->
        items |> Enum.reject(&legal_notice?/1) |> Source.collect(&attrs/1)

      {:ok, _} ->
        {:error, :unexpected_format}

      error ->
        error
    end
  end

  defp legal_notice?(%{"legal" => _}), do: true
  defp legal_notice?(_), do: false

  defp attrs(job) do
    %{
      source: id(),
      external_id: job["id"],
      url: job["url"],
      title: job["position"],
      company: job["company"],
      location: job["location"],
      description: job["description"],
      remote: true,
      tags: job["tags"],
      salary_min: job["salary_min"],
      salary_max: job["salary_max"],
      salary_currency: if(yearly?(job), do: "USD"),
      salary_period: if(yearly?(job), do: "year"),
      published_at: Timestamp.parse(job["date"])
    }
  end

  # Salaries are yearly and in dollars, but now and then an employer types an
  # hourly rate such as 26-32. Its period and currency are then left unknown.
  defp yearly?(job), do: is_integer(job["salary_min"]) and job["salary_min"] >= 5_000
end
