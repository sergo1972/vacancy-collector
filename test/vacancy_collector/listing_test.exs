defmodule VacancyCollector.ListingTest do
  use ExUnit.Case, async: true

  alias VacancyCollector.Listing

  @valid %{
    source: "test",
    external_id: 42,
    url: "https://example.com/jobs/42?a=1&b=2",
    title: " Elixir &amp; Phoenix <b>developer</b> ",
    company: "Acme"
  }

  test "cleans text and converts a numeric id" do
    assert {:ok, listing} = Listing.new(@valid)
    assert listing.title == "Elixir & Phoenix developer"
    assert listing.external_id == "42"
    assert listing.url == "https://example.com/jobs/42?a=1&b=2"
    refute listing.remote
  end

  test "requires id, link, title and company" do
    for field <- [:external_id, :url, :title, :company], blank <- [nil, "", "  ", %{}] do
      assert Listing.new(Map.put(@valid, field, blank)) == {:error, {:missing, field}}
    end
  end

  test "accepts only http links" do
    for url <- ["javascript:alert(1)", "/jobs/42", "ftp://example.com/42", "https://"] do
      assert Listing.new(%{@valid | url: url}) == {:error, :invalid_url}
    end
  end

  test "zero and unreadable salaries mean not specified" do
    attrs = Map.merge(@valid, %{salary_min: 0, salary_max: "competitive"})
    assert {:ok, %{salary_min: nil, salary_max: nil}} = Listing.new(attrs)

    attrs = Map.merge(@valid, %{salary_min: "1000", salary_max: 2000.4})
    assert {:ok, %{salary_min: 1000, salary_max: 2000}} = Listing.new(attrs)
  end

  test "tags are lowercased and unique" do
    attrs = Map.put(@valid, :tags, ["Elixir", "elixir", "", nil, "OTP"])
    assert {:ok, %{tags: ["elixir", "otp"]}} = Listing.new(attrs)
    assert {:ok, %{tags: []}} = Listing.new(Map.put(@valid, :tags, "elixir"))
  end
end
