defmodule VacancyCollector.TextTest do
  use ExUnit.Case, async: true

  alias VacancyCollector.Text

  doctest Text

  test "drops scripts, styles and comments together with their content" do
    html = "<style>p{}</style>Hello<!-- secret --> <script>alert(1)</script>world"
    assert Text.from_html(html) == "Hello world"
  end

  test "keeps a plain less-than sign" do
    assert Text.from_html("latency < 5 ms and throughput > 10k") ==
             "latency < 5 ms and throughput > 10k"
  end

  test "decodes named and numeric entities and leaves unknown ones as they are" do
    assert Text.from_html("R&amp;D &#8364;50 &#x20AC;60 &unknown;") == "R&D €50 €60 &unknown;"
  end

  test "an escaped tag is text, not markup" do
    assert Text.from_html("use &lt;b&gt; for bold") == "use <b> for bold"
  end

  test "removes what Postgres would reject" do
    assert Text.from_html(<<"a", 0, "b", 0xFF, "c">>) == "abc"
    assert Text.from_html("bad &#xD800; codepoint") == "bad codepoint"
  end
end
