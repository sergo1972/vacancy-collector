defmodule VacancyCollector.DataCase do
  @moduledoc "Tests that use the database. Every test runs in its own transaction."

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      import Ecto.Query
      import VacancyCollector.Factory

      alias VacancyCollector.Repo
    end
  end

  setup tags do
    setup_sandbox(tags)
  end

  def setup_sandbox(tags) do
    pid = Sandbox.start_owner!(VacancyCollector.Repo, shared: not tags[:async])
    on_exit(fn -> Sandbox.stop_owner(pid) end)
  end
end
