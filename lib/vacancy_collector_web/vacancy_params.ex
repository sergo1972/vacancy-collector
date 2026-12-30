defmodule VacancyCollectorWeb.VacancyParams do
  @moduledoc "Checks the query string of `GET /api/v1/vacancies`."

  import Ecto.Changeset

  alias VacancyCollector.Sources

  @types %{
    after: :integer,
    before: :integer,
    limit: :integer,
    q: :string,
    source: :string,
    tag: :string,
    remote: :boolean
  }

  @max_id 9_223_372_036_854_775_807

  @spec parse(map()) :: {:ok, map()} | {:error, Ecto.Changeset.t()}
  def parse(params) do
    {%{limit: 50}, @types}
    |> cast(params, Map.keys(@types))
    |> validate_number(:limit, greater_than: 0, less_than_or_equal_to: 100)
    |> validate_number(:after, greater_than_or_equal_to: 0, less_than_or_equal_to: @max_id)
    |> validate_number(:before, greater_than: 0, less_than_or_equal_to: @max_id)
    |> validate_length(:q, max: 100)
    |> validate_length(:tag, max: 100)
    # Postgres does not accept a NUL byte in text.
    |> validate_format(:q, ~r/^[^\0]*$/)
    |> validate_format(:tag, ~r/^[^\0]*$/)
    |> validate_inclusion(:source, Sources.ids(), message: "is unknown, see /api/v1/sources")
    |> validate_one_cursor()
    |> apply_action(:validate)
  end

  defp validate_one_cursor(changeset) do
    if get_change(changeset, :after) && get_change(changeset, :before),
      do: add_error(changeset, :before, "cannot be combined with after"),
      else: changeset
  end
end
