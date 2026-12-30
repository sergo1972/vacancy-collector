defmodule VacancyCollector.CollectorTest do
  use VacancyCollector.DataCase, async: true

  import ExUnit.CaptureLog

  alias VacancyCollector.{Collector, FetchRun, Fixtures, HTTP, Vacancies, Vacancy}
  alias VacancyCollector.Sources.HabrCareer
  alias VacancyCollector.Workers.{CloseStale, FetchSource}

  defp stub_pages(pages) do
    Req.Test.stub(HTTP, fn conn ->
      conn = Plug.Conn.fetch_query_params(conn)

      case Map.fetch!(pages, conn.query_params["page"]) do
        body when is_binary(body) -> Plug.Conn.send_resp(conn, 200, body)
        status -> Plug.Conn.send_resp(conn, status, "error")
      end
    end)
  end

  @empty_feed "<rss><channel></channel></rss>"

  test "reads all pages, saves vacancies and the run" do
    stub_pages(%{"1" => Fixtures.read("habr_career.xml"), "2" => @empty_feed, "3" => @empty_feed})

    assert {:ok, run} = Collector.run(HabrCareer)

    assert %{status: "ok", fetched: 3, skipped: 1, new_vacancies: 3, new_postings: 3, error: nil} =
             run

    assert Repo.aggregate(Vacancy, :count) == 3
    assert Vacancies.last_runs()["habr_career"].id == run.id
  end

  test "keeps the first pages when a later one fails" do
    stub_pages(%{"1" => Fixtures.read("habr_career.xml"), "2" => 404})

    capture_log(fn ->
      assert {:ok, %{status: "partial", fetched: 3, error: error}} = Collector.run(HabrCareer)
      assert error =~ "404"
    end)

    assert Repo.aggregate(Vacancy, :count) == 3
  end

  test "a temporary failure is repeated" do
    {:ok, attempts} = Agent.start_link(fn -> 0 end)

    Req.Test.stub(HTTP, fn conn ->
      case Agent.get_and_update(attempts, &{&1, &1 + 1}) do
        0 -> Plug.Conn.send_resp(conn, 503, "try later")
        _ -> Plug.Conn.send_resp(conn, 200, Fixtures.read("habr_career.xml"))
      end
    end)

    capture_log(fn -> assert {:ok, %{status: "ok"}} = Collector.run(HabrCareer) end)
  end

  test "a page of HTML instead of the feed is a failure, not an empty result" do
    stub_pages(%{"1" => "<html><body>Maintenance</body></html>"})

    capture_log(fn ->
      assert {:error, %{status: "failed", error: ":not_rss"}} = Collector.run(HabrCareer)
    end)

    assert Repo.aggregate(FetchRun, :count) == 1
  end

  test "a feed without a single readable item is a failure" do
    body = "<rss><channel><item><title>x</title></item></channel></rss>"
    stub_pages(%{"1" => body, "2" => @empty_feed, "3" => @empty_feed})

    capture_log(fn ->
      assert {:error, %{status: "failed", error: error}} = Collector.run(HabrCareer)
      assert error == "no readable vacancies in the response (skipped 1)"
    end)
  end

  describe "FetchSource worker" do
    use Oban.Testing, repo: VacancyCollector.Repo

    test "succeeds and fails together with the source" do
      stub_pages(%{
        "1" => Fixtures.read("habr_career.xml"),
        "2" => @empty_feed,
        "3" => @empty_feed
      })

      assert :ok = perform_job(FetchSource, %{source: "habr_career"})

      stub_pages(%{"1" => 404})

      capture_log(fn ->
        assert {:error, "{:http_status, 404}"} =
                 perform_job(FetchSource, %{source: "habr_career"})
      end)
    end

    test "does not retry an unknown source" do
      assert {:cancel, _} = perform_job(FetchSource, %{source: "nope"})
    end

    test "the same source is not queued twice" do
      {:ok, first} = Oban.insert(FetchSource.new(%{source: "jobicy"}))
      {:ok, second} = Oban.insert(FetchSource.new(%{source: "jobicy"}))
      assert second.conflict?
      assert first.id == second.id
    end

    test "Release.fetch_all queues every source" do
      assert :ok = VacancyCollector.Release.fetch_all()
      queued = for job <- all_enqueued(worker: FetchSource), do: job.args["source"]
      assert Enum.sort(queued) == Enum.sort(VacancyCollector.Sources.ids())
    end

    test "the schedule covers every source" do
      {_, options} =
        :vacancy_collector
        |> Application.fetch_env!(Oban)
        |> Keyword.fetch!(:plugins)
        |> Enum.find(&match?({Oban.Plugins.Cron, _}, &1))

      scheduled = for {_, FetchSource, args: %{source: id}} <- options[:crontab], do: id
      assert Enum.sort(scheduled) == Enum.sort(VacancyCollector.Sources.ids())
    end

    test "CloseStale closes only what has not been seen for 30 days" do
      now = DateTime.utc_now()
      old = insert_vacancy()
      insert_vacancy()

      Repo.update_all(from(v in Vacancy, where: v.id == ^old.id),
        set: [last_seen_at: DateTime.add(now, -31, :day)]
      )

      assert {:ok, 1} = perform_job(CloseStale, %{})
      assert Repo.get!(Vacancy, old.id).closed_at
      assert Repo.aggregate(from(v in Vacancy, where: is_nil(v.closed_at)), :count) == 1
    end
  end
end
