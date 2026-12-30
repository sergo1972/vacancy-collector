defmodule VacancyCollector.Listing do
  @moduledoc """
  One vacancy as a single source describes it.

  Every source module turns its own JSON or RSS into this struct, so the rest of
  the service (deduplication, storage, API) never sees source-specific fields.
  """

  alias VacancyCollector.Text

  @enforce_keys [:source, :external_id, :url, :title, :company]
  defstruct [
    :source,
    :external_id,
    :url,
    :title,
    :company,
    :location,
    :description,
    :salary_min,
    :salary_max,
    :salary_currency,
    :salary_period,
    :salary_text,
    :published_at,
    remote: false,
    tags: []
  ]

  @type t :: %__MODULE__{
          source: String.t(),
          external_id: String.t(),
          url: String.t(),
          title: String.t(),
          company: String.t(),
          location: String.t() | nil,
          description: String.t() | nil,
          salary_min: non_neg_integer() | nil,
          salary_max: non_neg_integer() | nil,
          salary_currency: String.t() | nil,
          salary_period: String.t() | nil,
          salary_text: String.t() | nil,
          published_at: DateTime.t() | nil,
          remote: boolean(),
          tags: [String.t()]
        }

  @max_description 5_000
  @max_string 500

  @doc """
  Builds a listing from raw attributes.

  Returns `{:error, {:missing, field}}` when a field we cannot live without is
  blank, and `{:error, :invalid_url}` when the link is not http(s). The caller
  skips such an item and keeps the rest of the feed.
  """
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  def new(attrs) do
    attrs = %{
      source: attrs.source,
      external_id: string(attrs[:external_id]),
      url: url(attrs[:url]),
      title: string(attrs[:title]),
      company: string(attrs[:company]),
      location: string(attrs[:location]),
      description: description(attrs[:description]),
      salary_min: amount(attrs[:salary_min]),
      salary_max: amount(attrs[:salary_max]),
      salary_currency: string(attrs[:salary_currency]),
      salary_period: period(attrs[:salary_period]),
      salary_text: string(attrs[:salary_text]),
      published_at: attrs[:published_at],
      remote: attrs[:remote] == true,
      tags: tags(attrs[:tags])
    }

    with :ok <- require_fields(attrs, [:external_id, :url, :title, :company]),
         :ok <- require_http(attrs.url) do
      {:ok, struct!(__MODULE__, attrs)}
    end
  end

  defp require_fields(attrs, fields) do
    case Enum.find(fields, &is_nil(attrs[&1])) do
      nil -> :ok
      field -> {:error, {:missing, field}}
    end
  end

  defp require_http(url) do
    case URI.new(url) do
      {:ok, %URI{scheme: scheme, host: host}}
      when scheme in ["http", "https"] and is_binary(host) and host != "" ->
        :ok

      _ ->
        {:error, :invalid_url}
    end
  end

  # A cut link is a broken link, so an over-long one is dropped instead.
  defp url(value) when is_binary(value) do
    url = String.trim(value)
    if String.valid?(url) and byte_size(url) in 1..2_000, do: url
  end

  defp url(_), do: nil

  defp string(nil), do: nil
  defp string(value) when is_integer(value), do: Integer.to_string(value)

  defp string(value) when is_binary(value) do
    case value |> Text.from_html() |> String.slice(0, @max_string) do
      "" -> nil
      text -> text
    end
  end

  defp string(_), do: nil

  defp description(value) when is_binary(value) do
    case value |> Text.from_html() |> String.slice(0, @max_description) do
      "" -> nil
      text -> text
    end
  end

  defp description(_), do: nil

  # "200 000" means nothing until it is known whether it is a month or a year.
  defp period(value) when value in ["hour", "hourly"], do: "hour"
  defp period(value) when value in ["month", "monthly"], do: "month"
  defp period(value) when value in ["year", "yearly"], do: "year"
  defp period(_), do: nil

  # Sources use 0 for "not specified".
  defp amount(value) when is_integer(value) and value > 0, do: value
  defp amount(value) when is_float(value) and value > 0, do: round(value)

  defp amount(value) when is_binary(value) do
    case Integer.parse(value) do
      {number, _} when number > 0 -> number
      _ -> nil
    end
  end

  defp amount(_), do: nil

  defp tags(tags) when is_list(tags) do
    tags
    |> Enum.map(&string/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&String.downcase/1)
    |> Enum.uniq()
  end

  defp tags(_), do: []
end
