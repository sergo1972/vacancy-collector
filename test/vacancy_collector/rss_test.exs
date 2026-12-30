defmodule VacancyCollector.RSSTest do
  use ExUnit.Case, async: true

  alias VacancyCollector.RSS

  defp feed(items),
    do: ~s(<?xml version="1.0"?><rss version="2.0"><channel>#{items}</channel></rss>)

  test "keeps repeated tags and ignores nested markup outside items" do
    xml = feed("<title>Feed</title><item><category>a</category><category>b</category></item>")
    assert RSS.items(xml) == {:ok, [%{"category" => ["a", "b"]}]}
  end

  test "joins text, entities and CDATA in one value" do
    xml = feed("<item><title>R&amp;D <![CDATA[<b>lead</b>]]></title></item>")
    assert RSS.items(xml) == {:ok, [%{"title" => ["R&D <b>lead</b>"]}]}
  end

  test "an empty feed is valid" do
    assert RSS.items(feed("")) == {:ok, []}
  end

  test "an HTML page or broken XML is an error" do
    assert RSS.items("<html><body>Maintenance</body></html>") == {:error, :not_rss}
    assert {:error, {:invalid_xml, _}} = RSS.items("<rss><channel>")
    assert {:error, {:invalid_xml, _}} = RSS.items("")
  end

  test "refuses documents that declare entities" do
    xml = """
    <?xml version="1.0"?>
    <!DOCTYPE rss [<!ENTITY a "aaaa"><!ENTITY file SYSTEM "file:///etc/passwd">]>
    <rss><channel><item><title>&a;&file;</title></item></channel></rss>
    """

    assert {:error, {:invalid_xml, _}} = RSS.items(xml)
  end
end
