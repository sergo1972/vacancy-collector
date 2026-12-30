defmodule VacancyCollectorWeb.ConnCase do
  @moduledoc "Tests of the HTTP API."

  use ExUnit.CaseTemplate

  using do
    quote do
      import Phoenix.ConnTest
      import Plug.Conn
      import VacancyCollector.Factory

      alias VacancyCollector.Repo

      @endpoint VacancyCollectorWeb.Endpoint
    end
  end

  setup tags do
    VacancyCollector.DataCase.setup_sandbox(tags)
    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end
end
