defmodule VacancyCollector.Fixtures do
  @moduledoc "Saved source responses. The companies and vacancies in them are made up."

  @dir Path.expand("fixtures", __DIR__)

  def read(name), do: @dir |> Path.join(name) |> File.read!()
end
