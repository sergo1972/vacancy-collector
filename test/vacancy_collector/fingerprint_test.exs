defmodule VacancyCollector.FingerprintTest do
  use ExUnit.Case, async: true

  alias VacancyCollector.Fingerprint

  doctest Fingerprint

  defp same?({company_a, title_a}, {company_b, title_b}) do
    Fingerprint.compute(company_a, title_a) == Fingerprint.compute(company_b, title_b)
  end

  describe "the same vacancy" do
    for {a, b} <- [
          {{"Acme", "Backend Developer"}, {"ACME Inc.", "Back-End Developer"}},
          {{"Acme", "Full Stack Engineer"}, {"Acme, Ltd", "Fullstack Engineer (Remote)"}},
          {{"Acme", "Elixir Engineer (m/w/d)"}, {"Acme GmbH", "Elixir Engineer"}},
          {{"Acme", "Engineer, Backend"}, {"Acme", "Backend Engineer"}},
          {{"Acme", "Golang Developer"}, {"Acme", "Go Developer"}},
          {{"Café Noir", "Data Analyst"}, {"Cafe Noir", "Data Analyst"}},
          {{"ООО «Ромашка»", "Java-разработчик"}, {"Ромашка", "Java разработчик (удалённо)"}},
          {{"Василёк", "Ведущий аналитик"}, {"Василек", "ведущий аналитик"}}
        ] do
      test "#{inspect(a)} and #{inspect(b)}" do
        assert same?(unquote(Macro.escape(a)), unquote(Macro.escape(b)))
      end
    end
  end

  describe "different vacancies" do
    for {a, b} <- [
          {{"Acme", "Backend Engineer"}, {"Globex", "Backend Engineer"}},
          {{"Acme", "Junior Backend Engineer"}, {"Acme", "Senior Backend Engineer"}},
          {{"Acme", "Backend Engineer"}, {"Acme", "Frontend Engineer"}},
          {{"Acme", "C++ Developer"}, {"Acme", "C# Developer"}},
          {{"Acme", "C Developer"}, {"Acme", "C++ Developer"}},
          {{"Acme", "Java Developer"}, {"Acme", "JavaScript Developer"}},
          {{"Acme", "Developer Level 1"}, {"Acme", "Developer Level 2"}},
          {{"Acme", "Инженер"}, {"Acme", "Ведущий инженер"}}
        ] do
      test "#{inspect(a)} and #{inspect(b)}" do
        refute same?(unquote(Macro.escape(a)), unquote(Macro.escape(b)))
      end
    end
  end

  test "company and title do not run into each other" do
    refute same?({"Acme Data", "Engineer"}, {"Acme", "Data Engineer"})
  end

  test "names made only of dropped words keep a non-empty key" do
    assert Fingerprint.company_key("Company Ltd") == "company ltd"
    assert Fingerprint.title_key("Remote") == "remote"
    assert Fingerprint.company_key("!!!") == "!!!"
  end

  test "й stays different from и" do
    refute Fingerprint.company_key("Май") == Fingerprint.company_key("Маи")
  end
end
