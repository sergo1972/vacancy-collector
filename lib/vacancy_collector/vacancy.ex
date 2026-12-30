defmodule VacancyCollector.Vacancy do
  @moduledoc "One real vacancy. It may be posted on several boards, see `VacancyCollector.Posting`."

  use Ecto.Schema

  alias VacancyCollector.Posting

  @type t :: %__MODULE__{}

  schema "vacancies" do
    field :fingerprint, :string
    field :title, :string
    field :company, :string
    field :location, :string
    field :description, :string
    field :remote, :boolean, default: false
    field :salary_min, :integer
    field :salary_max, :integer
    field :salary_currency, :string
    field :salary_period, :string
    field :salary_text, :string
    field :tags, {:array, :string}, default: []
    field :published_at, :utc_datetime
    field :last_seen_at, :utc_datetime_usec
    field :closed_at, :utc_datetime_usec

    has_many :postings, Posting

    timestamps(type: :utc_datetime_usec)
  end
end
