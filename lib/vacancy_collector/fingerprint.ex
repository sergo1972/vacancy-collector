defmodule VacancyCollector.Fingerprint do
  @moduledoc """
  Decides whether two listings are the same vacancy.

  The same job is often posted on several boards with small differences:

      "Senior Backend Engineer (m/f/d)" at "Acme GmbH"
      "Sr. Back-end Engineer, Remote"   at "ACME"

  Both titles and companies are reduced to a canonical set of words, and the
  fingerprint is a hash of the result. Equal fingerprints mean the same vacancy.

  The rule is deliberately strict. A missed duplicate costs the reader one extra
  line in the feed; a false match hides a real vacancy forever. So the seniority
  ("junior", "senior") always stays in the fingerprint and there is no fuzzy
  matching on similar words.
  """

  @legal_forms ~w(inc incorporated llc ltd limited gmbh ag se bv nv sa sas sl srl oy ab as aps
                  plc corp corporation co company kg ug pty
                  ооо оао зао пао ао ип тоо)

  # Words that describe the format of work or the ad itself, not the job.
  @title_noise ~w(remote remotely anywhere worldwide hybrid onsite fulltime parttime
                  mfd mwd fmd wmd mfx mwx mfdx mwdx all genders
                  a an the in at for of and or to with и в на с для
                  удаленно удаленная удаленный удаленка вакансия требуется)

  # Applied to the lowercased text before it is split into words.
  @phrases [
    {~r/\bfull[\s-]*stack\b/u, "fullstack"},
    {~r/\bback[\s-]*end\b/u, "backend"},
    {~r/\bfront[\s-]*end\b/u, "frontend"},
    {~r/\bfull[\s-]time\b/u, "fulltime"},
    {~r/\bpart[\s-]time\b/u, "parttime"},
    {~r/\bon[\s-]site\b/u, "onsite"},
    {~r/\((?:[mfwdx]|div|gn|h)(?:\s*[\/|,*]\s*(?:[mfwdx]|div|gn|h))+\)/u, " "},
    {~r/\bc\+\+/u, "cplusplus"},
    {~r/\bc#/u, "csharp"},
    {~r/\bf#/u, "fsharp"},
    {~r/\.net\b/u, "dotnet"}
  ]

  @synonyms %{
    "sr" => "senior",
    "snr" => "senior",
    "jr" => "junior",
    "mid" => "middle",
    "dev" => "developer",
    "devs" => "developer",
    "eng" => "engineer",
    "mgr" => "manager",
    "js" => "javascript",
    "ts" => "typescript",
    "golang" => "go",
    "reactjs" => "react",
    "vuejs" => "vue",
    "nodejs" => "node"
  }

  @doc """
  Returns a 64-character hex fingerprint for a company and a title.

      iex> alias VacancyCollector.Fingerprint
      iex> Fingerprint.compute("Acme GmbH", "Senior Backend Engineer (m/f/d)") ==
      ...>   Fingerprint.compute("ACME", "Sr. Back-end Engineer, Remote")
      true
      iex> Fingerprint.compute("Acme", "Backend Engineer") ==
      ...>   Fingerprint.compute("Acme", "Senior Backend Engineer")
      false
  """
  @spec compute(String.t(), String.t()) :: String.t()
  def compute(company, title) do
    :crypto.hash(:sha256, [company_key(company), 0, title_key(title)])
    |> Base.encode16(case: :lower)
  end

  @doc "Canonical form of a company name: lowercase words without legal forms."
  @spec company_key(String.t()) :: String.t()
  def company_key(company) do
    words = company |> fold() |> words()

    # A company really called "Company" or "SE" must not become an empty key.
    case Enum.reject(words, &(&1 in @legal_forms)) do
      [] -> fallback(words, company)
      kept -> Enum.join(kept, " ")
    end
  end

  @doc "Canonical form of a title: the sorted set of meaningful words."
  @spec title_key(String.t()) :: String.t()
  def title_key(title) do
    words =
      @phrases
      |> Enum.reduce(fold(title), fn {pattern, replacement}, acc ->
        String.replace(acc, pattern, replacement)
      end)
      |> words()
      |> Enum.map(&Map.get(@synonyms, &1, &1))

    case Enum.reject(words, &(&1 in @title_noise)) do
      [] -> fallback(words, title)
      kept -> kept |> Enum.sort() |> Enum.dedup() |> Enum.join(" ")
    end
  end

  defp fallback([], raw), do: fold(raw)
  defp fallback(words, _raw), do: Enum.join(words, " ")

  # NFD splits "é" into "e" and a combining accent, and dropping the accent makes
  # "Café" and "Cafe" equal. Cyrillic "й" is a letter of its own, so it is put
  # back together; "ё" is folded to "е", as people write both.
  defp fold(text) do
    text
    |> String.downcase()
    |> String.replace("й", "\u{E000}")
    |> String.normalize(:nfd)
    |> String.replace(~r/\p{Mn}/u, "")
    |> String.replace("\u{E000}", "й")
    |> String.trim()
  end

  defp words(text), do: String.split(text, ~r/[^\p{L}\p{N}]+/u, trim: true)
end
