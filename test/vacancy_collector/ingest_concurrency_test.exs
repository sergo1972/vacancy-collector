defmodule VacancyCollector.IngestConcurrencyTest do
  # Real parallel transactions, so the sandbox is switched off and the test
  # cleans up after itself.
  use ExUnit.Case, async: false

  import Ecto.Query
  import VacancyCollector.Factory

  alias Ecto.Adapters.SQL.Sandbox
  alias VacancyCollector.{Ingest, Posting, Repo, Vacancy}

  setup do
    Sandbox.mode(Repo, :auto)

    on_exit(fn ->
      Repo.delete_all(Vacancy)
      Sandbox.mode(Repo, :manual)
    end)
  end

  test "boards read at the same moment do not create duplicates" do
    boards = ~w(remotive jobicy remote_ok arbeitnow we_work_remotely)

    results =
      boards
      |> Task.async_stream(
        fn board ->
          listings = for n <- 1..20, do: listing(source: board, title: "Job number #{n}")
          Ingest.run(board, listings)
        end,
        max_concurrency: length(boards)
      )
      |> Enum.map(fn {:ok, {:ok, stats}} -> stats end)

    assert results |> Enum.map(& &1.new_vacancies) |> Enum.sum() == 20
    assert Repo.aggregate(Vacancy, :count) == 20
    assert Repo.aggregate(Posting, :count) == 100
  end

  test "a second fetch waits until the first one commits" do
    test = self()

    first =
      Task.async(fn ->
        Repo.transaction(fn ->
          {:ok, _} = Ingest.run("remotive", [listing(title: "First")])
          send(test, :first_saved)
          receive do: (:commit -> :ok)
        end)
      end)

    assert_receive :first_saved, 5_000

    second =
      Task.async(fn -> Ingest.run("jobicy", [listing(source: "jobicy", title: "Second")]) end)

    # Without the lock the second vacancy would be visible here, before the first.
    refute Task.yield(second, 200)
    assert Repo.aggregate(Vacancy, :count) == 0

    send(first.pid, :commit)
    Task.await(first)
    Task.await(second)

    assert Repo.all(from v in Vacancy, order_by: v.id, select: v.title) == ["First", "Second"]
  end
end
