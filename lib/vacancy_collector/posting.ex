defmodule VacancyCollector.Posting do
  @moduledoc "An advert of a vacancy on one board."

  use Ecto.Schema

  alias VacancyCollector.Vacancy

  @type t :: %__MODULE__{}

  schema "postings" do
    field :source, :string
    field :external_id, :string
    field :url, :string
    field :location, :string
    field :published_at, :utc_datetime
    field :last_seen_at, :utc_datetime_usec

    belongs_to :vacancy, Vacancy

    timestamps(type: :utc_datetime_usec)
  end
end
