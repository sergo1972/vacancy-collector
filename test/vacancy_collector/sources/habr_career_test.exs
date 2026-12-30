defmodule VacancyCollector.Sources.HabrCareerTest do
  use ExUnit.Case, async: true

  alias VacancyCollector.Fixtures
  alias VacancyCollector.Sources.HabrCareer

  setup_all do
    {:ok, listings, skipped} = HabrCareer.parse(Fixtures.read("habr_career.xml"))
    %{listings: listings, skipped: skipped}
  end

  test "takes the city and the salary out of the title", %{listings: [listing | _]} do
    assert listing.title == "Backend-разработчик (Elixir)"
    assert listing.company == "Ромашка"
    assert listing.location == "Казань"
    assert {listing.salary_min, listing.salary_max} == {200_000, 260_000}
    assert {listing.salary_currency, listing.salary_period} == {"RUB", "month"}
    assert listing.remote
    assert listing.tags == ["middle", "elixir", "postgresql"]
    assert listing.published_at == ~U[2026-12-28 08:29:47Z]
  end

  test "keeps quotes and brackets that belong to the title", %{listings: listings} do
    listing = Enum.at(listings, 1)
    assert listing.title == "Аналитик «под ключ» (ГИС)"
    assert listing.company == "ИТ-компания «Василёк»"
    assert listing.location == nil
    refute listing.remote
  end

  test "survives a bad date and a salary with one bound", %{listings: listings} do
    listing = Enum.at(listings, 2)
    assert listing.title == "Инженер R&D"
    assert listing.published_at == nil
    assert {listing.salary_min, listing.salary_max} == {nil, 5000}
    assert listing.salary_currency == "USD"
  end

  test "skips an item without a company", %{listings: listings, skipped: skipped} do
    assert length(listings) == 3
    assert skipped == 1
  end

  test "requests several pages of the same feed" do
    assert [%{params: [page: 1]} | _] = pages = HabrCareer.pages()
    assert pages |> Enum.map(& &1.url) |> Enum.uniq() |> length() == 1
  end
end
