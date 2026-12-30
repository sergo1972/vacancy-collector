defmodule VacancyCollector.Source do
  @moduledoc """
  Contract for a vacancy source.

  A source only knows two things: which pages to ask for and how to read the
  answer. It does no HTTP itself, so every parser is a pure function that is
  tested against a saved response.
  """

  alias VacancyCollector.Listing

  @type page :: %{url: String.t(), params: keyword()}

  @doc "Stable identifier. It is stored in the database and shown in the API."
  @callback id() :: String.t()

  @doc "Name and link for attribution, as the sources ask in their terms."
  @callback name() :: String.t()
  @callback homepage() :: String.t()

  @doc "Pages to request, newest vacancies first."
  @callback pages() :: [page()]

  @doc "Reads one response body. Broken items are counted, not raised."
  @callback parse(body :: binary()) ::
              {:ok, [Listing.t()], skipped :: non_neg_integer()} | {:error, term()}

  @doc """
  Runs `fun` for every raw item and splits the result into listings and a number
  of skipped items. One malformed item must not lose the other 99.
  """
  @spec collect([term()], (term() -> map())) ::
          {:ok, [Listing.t()], non_neg_integer()}
  def collect(items, fun) do
    {listings, skipped} =
      Enum.reduce(items, {[], 0}, fn item, {listings, skipped} ->
        with %{} <- item,
             {:ok, listing} <- item |> fun.() |> Listing.new() do
          {[listing | listings], skipped}
        else
          _ -> {listings, skipped + 1}
        end
      end)

    {:ok, Enum.reverse(listings), skipped}
  end

  @doc "Decodes JSON without raising."
  @spec decode_json(binary()) :: {:ok, term()} | {:error, term()}
  def decode_json(body) do
    case JSON.decode(body) do
      {:ok, term} -> {:ok, term}
      {:error, reason} -> {:error, {:invalid_json, reason}}
    end
  end
end
