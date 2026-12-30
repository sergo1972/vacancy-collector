defmodule VacancyCollector.TimestampTest do
  use ExUnit.Case, async: true

  alias VacancyCollector.Timestamp

  doctest Timestamp

  test "applies positive and negative offsets" do
    assert Timestamp.parse("Tue, 29 Dec 2026 01:00:00 +0300") == ~U[2026-12-28 22:00:00Z]
    assert Timestamp.parse("Tue, 29 Dec 2026 01:00:00 -0530") == ~U[2026-12-29 06:30:00Z]
    assert Timestamp.parse("2026-12-29T01:00:00+07:00") == ~U[2026-12-28 18:00:00Z]
  end

  test "reads GMT, a missing weekday and missing seconds" do
    assert Timestamp.parse("29 Dec 2026 01:00 GMT") == ~U[2026-12-29 01:00:00Z]
  end

  test "reads a space instead of T, a bare date and fractions of a second" do
    assert Timestamp.parse("2026-12-29 01:02:03") == ~U[2026-12-29 01:02:03Z]
    assert Timestamp.parse("2026-12-29") == ~U[2026-12-29 00:00:00Z]
    assert Timestamp.parse("2026-12-29T01:02:03.123456Z") == ~U[2026-12-29 01:02:03Z]
  end

  test "returns nil for anything it cannot read" do
    for value <- [nil, "", "soon", "31 Feb 2026 10:00 GMT", "29 Foo 2026 10:00", %{}, 1.5] do
      assert Timestamp.parse(value) == nil
    end
  end
end
