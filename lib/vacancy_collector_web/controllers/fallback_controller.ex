defmodule VacancyCollectorWeb.FallbackController do
  use VacancyCollectorWeb, :controller

  def call(conn, {:error, :not_found}) do
    conn |> put_status(404) |> json(%{errors: %{detail: "Not Found"}})
  end

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    errors = Ecto.Changeset.traverse_errors(changeset, &message/1)
    conn |> put_status(422) |> json(%{errors: errors})
  end

  # "must be less than %{number}" -> "must be less than 100"
  defp message({text, opts}) do
    Enum.reduce(opts, text, fn {key, value}, text ->
      String.replace(text, "%{#{key}}", fn _ -> to_string(value) end)
    end)
  end
end
