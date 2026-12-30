defmodule VacancyCollector.Text do
  @moduledoc "Small text helpers shared by the sources and the fingerprint."

  @entities %{
    "amp" => "&",
    "lt" => "<",
    "gt" => ">",
    "quot" => "\"",
    "apos" => "'",
    "nbsp" => " ",
    "ndash" => "–",
    "mdash" => "—",
    "hellip" => "…",
    "laquo" => "«",
    "raquo" => "»",
    "rsquo" => "’",
    "lsquo" => "‘",
    "rdquo" => "”",
    "ldquo" => "“",
    "bull" => "•"
  }

  @doc """
  Turns an HTML fragment into one line of plain text.

  We never render this text as HTML, so a tag stripper is enough and there is no
  need for a full HTML parser here.

      iex> VacancyCollector.Text.from_html("<p>Elixir &amp; Phoenix</p><p>Remote</p>")
      "Elixir & Phoenix Remote"
  """
  @spec from_html(String.t()) :: String.t()
  def from_html(html) do
    html
    |> scrub()
    |> String.replace(~r/<(script|style)\b.*?<\/\1\s*>/isu, " ")
    |> String.replace(~r/<!--.*?-->/su, " ")
    |> String.replace(~r/<\/?[a-z][^>]*>/iu, " ")
    |> unescape()
    |> squish()
  end

  @doc "Collapses any run of whitespace (including non-breaking spaces) and trims."
  @spec squish(String.t()) :: String.t()
  def squish(text), do: text |> String.replace(~r/[\s\x{00A0}\x{200B}]+/u, " ") |> String.trim()

  @doc "Replaces HTML entities with the characters they stand for."
  @spec unescape(String.t()) :: String.t()
  def unescape(text) do
    Regex.replace(~r/&(#x[0-9a-f]{1,6}|#[0-9]{1,7}|[a-z]+);/iu, text, fn whole, entity ->
      decode_entity(String.downcase(entity)) || whole
    end)
  end

  # Postgres rejects NUL bytes and invalid UTF-8, so drop them at the border.
  defp scrub(text), do: text |> String.replace_invalid("") |> String.replace(<<0>>, "")

  defp decode_entity("#x" <> hex), do: codepoint(String.to_integer(hex, 16))
  defp decode_entity("#" <> decimal), do: codepoint(String.to_integer(decimal))
  defp decode_entity(name), do: @entities[name]

  defp codepoint(cp) when cp in 1..0xD7FF or cp in 0xE000..0x10FFFF, do: <<cp::utf8>>
  defp codepoint(_), do: ""
end
