defmodule VacancyCollector.FetchRun do
  @moduledoc """
  Result of reading one source once.

  Statuses: `ok`, `partial` (the first pages were read, a later one failed) and
  `failed` (nothing was read).
  """

  use Ecto.Schema

  @type t :: %__MODULE__{}

  schema "fetch_runs" do
    field :source, :string
    field :status, :string
    field :fetched, :integer, default: 0
    field :skipped, :integer, default: 0
    field :new_vacancies, :integer, default: 0
    field :new_postings, :integer, default: 0
    field :duration_ms, :integer
    field :error, :string

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end
end
