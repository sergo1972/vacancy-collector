defmodule VacancyCollectorWeb.VacancyControllerTest do
  use VacancyCollectorWeb.ConnCase, async: true

  import Ecto.Query

  alias VacancyCollector.Vacancy

  defp get_json(conn, path, params \\ %{}), do: conn |> get(path, params) |> json_response(200)
  defp titles(%{"data" => data}), do: Enum.map(data, & &1["title"])

  defp insert_numbered(count) do
    for n <- 1..count, do: insert_vacancy(title: "Job #{n}").id
  end

  describe "GET /api/v1/vacancies" do
    test "returns an empty page with an untouched cursor", %{conn: conn} do
      assert get_json(conn, "/api/v1/vacancies", %{after: 7}) == %{
               "data" => [],
               "meta" => %{"count" => 0, "has_more" => false, "after" => 7, "before" => nil}
             }
    end

    test "shows the vacancy with all its postings", %{conn: conn} do
      insert_vacancy(
        title: "Elixir Developer",
        company: "Acme",
        salary_min: 1000,
        salary_currency: "EUR"
      )

      insert_vacancy(source: "jobicy", title: "Elixir Dev", company: "ACME Inc")

      assert %{"data" => [vacancy]} = get_json(conn, "/api/v1/vacancies")
      assert vacancy["title"] == "Elixir Developer"

      assert vacancy["salary"] == %{
               "min" => 1000,
               "max" => nil,
               "currency" => "EUR",
               "period" => nil,
               "text" => nil
             }

      assert Enum.map(vacancy["postings"], & &1["source"]) == ["remotive", "jobicy"]
      assert Enum.all?(vacancy["postings"], &String.starts_with?(&1["url"], "https://"))
    end

    test "polling with after returns every vacancy once, oldest first", %{conn: conn} do
      insert_numbered(5)

      page1 = get_json(conn, "/api/v1/vacancies", %{after: 0, limit: 2})
      assert titles(page1) == ["Job 1", "Job 2"]
      assert page1["meta"]["has_more"]

      page2 = get_json(conn, "/api/v1/vacancies", %{after: page1["meta"]["after"], limit: 2})
      assert titles(page2) == ["Job 3", "Job 4"]

      page3 = get_json(conn, "/api/v1/vacancies", %{after: page2["meta"]["after"], limit: 2})
      assert titles(page3) == ["Job 5"]
      refute page3["meta"]["has_more"]

      insert_vacancy(title: "Job 6")
      page4 = get_json(conn, "/api/v1/vacancies", %{after: page3["meta"]["after"], limit: 2})
      assert titles(page4) == ["Job 6"]
    end

    test "without a cursor the newest come first, before goes back", %{conn: conn} do
      insert_numbered(3)

      page1 = get_json(conn, "/api/v1/vacancies", %{limit: 2})
      assert titles(page1) == ["Job 3", "Job 2"]

      page2 = get_json(conn, "/api/v1/vacancies", %{limit: 2, before: page1["meta"]["before"]})
      assert titles(page2) == ["Job 1"]
    end

    test "filters", %{conn: conn} do
      insert_vacancy(title: "Elixir Developer", tags: ["OTP"], remote: true)
      insert_vacancy(source: "jobicy", title: "Повар", company: "Ромашка")
      insert_vacancy(source: "jobicy", title: "100% Remote Clerk", remote: true)

      for {params, expected} <- [
            {%{q: "elixir"}, ["Elixir Developer"]},
            {%{q: "developer ELIXIR"}, ["Elixir Developer"]},
            {%{q: "otp"}, ["Elixir Developer"]},
            {%{q: "ромашка"}, ["Повар"]},
            {%{q: "elixir повар"}, []},
            {%{q: "%"}, ["100% Remote Clerk"]},
            {%{q: "_"}, []},
            {%{tag: "OTP"}, ["Elixir Developer"]},
            {%{remote: true}, ["100% Remote Clerk", "Elixir Developer"]},
            {%{remote: false}, ["Повар"]},
            {%{source: "jobicy"}, ["100% Remote Clerk", "Повар"]},
            {%{source: "jobicy", remote: true}, ["100% Remote Clerk"]}
          ] do
        assert titles(get_json(conn, "/api/v1/vacancies", params)) == expected,
               "wrong result for #{inspect(params)}"
      end
    end

    test "hides closed vacancies", %{conn: conn} do
      vacancy = insert_vacancy()

      Repo.update_all(from(v in Vacancy, where: v.id == ^vacancy.id),
        set: [closed_at: DateTime.utc_now()]
      )

      assert get_json(conn, "/api/v1/vacancies")["data"] == []
    end

    test "answers with 4xx to broken encoding", %{conn: conn} do
      assert conn |> get("/api/v1/vacancies?q=%00") |> json_response(422)
      assert_error_sent 400, fn -> get(conn, "/api/v1/vacancies?q=%FF") end
    end

    test "explains what is wrong with the parameters", %{conn: conn} do
      for {params, field} <- [
            {%{limit: 0}, "limit"},
            {%{limit: 101}, "limit"},
            {%{limit: "ten"}, "limit"},
            {%{after: -1}, "after"},
            {%{after: "99999999999999999999"}, "after"},
            {%{after: 1, before: 5}, "before"},
            {%{source: "nope"}, "source"},
            {%{remote: "maybe"}, "remote"},
            {%{q: %{a: 1}}, "q"},
            {%{q: String.duplicate("a", 101)}, "q"}
          ] do
        response = conn |> get("/api/v1/vacancies", params) |> json_response(422)
        assert [_ | _] = response["errors"][field], "no error for #{inspect(params)}"
      end
    end
  end

  describe "GET /api/v1/vacancies/:id" do
    test "returns the full description", %{conn: conn} do
      description = String.duplicate("long text ", 100) |> String.trim()
      vacancy = insert_vacancy(description: description)

      assert %{"data" => data} = get_json(conn, "/api/v1/vacancies/#{vacancy.id}")
      assert data["description"] == description

      assert %{"data" => [%{"excerpt" => excerpt}]} = get_json(conn, "/api/v1/vacancies")
      assert String.length(excerpt) == 301
    end

    test "404 for an unknown or malformed id", %{conn: conn} do
      for id <- ["0", "999999", "abc", "1abc", "99999999999999999999"] do
        assert conn |> get("/api/v1/vacancies/#{id}") |> json_response(404)
      end
    end
  end
end
