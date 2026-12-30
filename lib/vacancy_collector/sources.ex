defmodule VacancyCollector.Sources do
  @moduledoc """
  Registry of the sources. To add one, write a module with the
  `VacancyCollector.Source` behaviour and put it in this list.
  """

  alias VacancyCollector.Sources

  @sources [
    Sources.HabrCareer,
    Sources.Remotive,
    Sources.RemoteOK,
    Sources.Arbeitnow,
    Sources.Jobicy,
    Sources.WeWorkRemotely
  ]

  @doc "All source modules."
  @spec all() :: [module()]
  def all, do: @sources

  @doc "Identifiers of all sources, for example to validate an API filter."
  @spec ids() :: [String.t()]
  def ids, do: Enum.map(@sources, & &1.id())

  @doc "Finds a source module by its identifier."
  @spec get(String.t()) :: {:ok, module()} | {:error, :unknown_source}
  def get(id) do
    case Enum.find(@sources, &(&1.id() == id)) do
      nil -> {:error, :unknown_source}
      source -> {:ok, source}
    end
  end
end
