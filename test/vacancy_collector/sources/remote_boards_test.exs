defmodule VacancyCollector.Sources.RemoteBoardsTest do
  use ExUnit.Case, async: true

  alias VacancyCollector.{Fixtures, Sources}
  alias VacancyCollector.Sources.{Arbeitnow, Jobicy, RemoteOK, Remotive, WeWorkRemotely}

  defp parse!(source, file) do
    {:ok, listings, skipped} = source.parse(Fixtures.read(file))
    {listings, skipped}
  end

  test "Remotive" do
    assert {[first, second], 0} = parse!(Remotive, "remotive.json")

    assert %{
             external_id: "101",
             title: "Elixir Engineer",
             company: "Acme",
             location: "Europe",
             remote: true,
             tags: ["elixir", "ai/ml"],
             salary_text: "$75k - $95k",
             salary_min: nil,
             description: "About Us We’re hiring",
             published_at: ~U[2026-12-17 08:53:56Z]
           } = first

    assert %{location: nil, salary_text: nil, description: nil} = second
  end

  test "Remote OK: skips the legal notice and an item without a title" do
    assert {[first, second], 1} = parse!(RemoteOK, "remote_ok.json")

    assert %{
             external_id: "201",
             title: "Backend Engineer",
             salary_min: 135_000,
             salary_max: 165_000,
             salary_currency: "USD",
             salary_period: "year",
             description: "About Fast & reliable",
             published_at: ~U[2026-12-29 02:20:14Z]
           } = first

    # 26-32 is an hourly rate, it must not be shown as 26 dollars a year.
    assert %{salary_min: 26, salary_currency: nil, salary_period: nil} = second
  end

  test "Arbeitnow: reads the description that is escaped twice" do
    assert {[listing], 0} = parse!(Arbeitnow, "arbeitnow.json")

    assert %{
             external_id: "techniker-berlin-301",
             company: "Acme GmbH",
             location: "Berlin",
             remote: false,
             tags: ["engineering"],
             description: "R&D team",
             published_at: ~U[2026-12-30 00:55:24Z]
           } = listing
  end

  test "Jobicy: falls back to the excerpt when there is no description" do
    assert {[first, second], 0} = parse!(Jobicy, "jobicy.json")

    assert %{
             external_id: "401",
             location: "Germany",
             description: "Full text",
             tags: ["data science & analytics"],
             salary_min: 96_000,
             salary_currency: "USD",
             salary_period: "year"
           } = first

    assert %{description: "Only an excerpt", salary_min: nil, tags: []} = second
  end

  test "We Work Remotely: splits the company from the title once" do
    assert {[listing], 1} = parse!(WeWorkRemotely, "we_work_remotely.xml")

    assert %{
             company: "Acme Inc",
             title: "Part Time: Growth & Marketing Manager",
             location: "Anywhere in the World",
             tags: ["sales and marketing"],
             description: "Headquarters: Berlin R&D",
             published_at: ~U[2026-12-28 12:40:32Z]
           } = listing
  end

  describe "every source" do
    for source <- Sources.all() do
      test "#{inspect(source)} returns an error for an unexpected answer" do
        for body <- ["", "oops", "{}", "[1", "<html></html>", ~s({"jobs": 1, "data": null})] do
          assert {:error, _} = unquote(source).parse(body)
        end
      end

      test "#{inspect(source)} asks for https pages and can be found by id" do
        assert [_ | _] = pages = unquote(source).pages()
        assert Enum.all?(pages, &String.starts_with?(&1.url, "https://"))
        assert Sources.get(unquote(source).id()) == {:ok, unquote(source)}
      end
    end

    test "has its own id" do
      assert Sources.ids() == Enum.uniq(Sources.ids())
    end
  end

  test "one broken item does not lose the others" do
    body =
      JSON.encode!(%{
        jobs: [
          nil,
          "text",
          %{},
          %{id: 1, url: "https://e.com", title: "A", company_name: "B", tags: 5}
        ]
      })

    assert {:ok, [%{title: "A", tags: []}], 3} = Remotive.parse(body)
  end
end
