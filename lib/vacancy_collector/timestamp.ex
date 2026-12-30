defmodule VacancyCollector.Timestamp do
  @moduledoc """
  Parses the date formats used by the sources into UTC `DateTime`.

  A date we cannot read becomes `nil`: a vacancy without a date is still useful.
  """

  @months ~w(jan feb mar apr may jun jul aug sep oct nov dec)
          |> Enum.with_index(1)
          |> Map.new()

  @rfc822 ~r/^(?:[a-z]{3},\s*)?(\d{1,2})\s+([a-z]{3})[a-z]*\s+(\d{4})\s+(\d{2}):(\d{2})(?::(\d{2}))?\s*(gmt|utc|ut|z|[+-]\d{4})?$/i

  @doc """
  Accepts ISO 8601 with or without an offset, RFC 822 (RSS) and Unix seconds.

      iex> VacancyCollector.Timestamp.parse("Mon, 28 Dec 2026 11:29:47 +0300")
      ~U[2026-12-28 08:29:47Z]
      iex> VacancyCollector.Timestamp.parse("2026-12-28T11:29:47")
      ~U[2026-12-28 11:29:47Z]
      iex> VacancyCollector.Timestamp.parse(1798457387)
      ~U[2026-12-28 11:29:47Z]
      iex> VacancyCollector.Timestamp.parse("yesterday")
      nil
  """
  @spec parse(term()) :: DateTime.t() | nil
  def parse(seconds) when is_integer(seconds) do
    case DateTime.from_unix(seconds) do
      {:ok, datetime} -> datetime
      _ -> nil
    end
  end

  def parse(text) when is_binary(text) do
    text = String.trim(text)
    iso8601(text) || naive(text) || date(text) || rfc822(text)
  end

  def parse(_), do: nil

  defp iso8601(text) do
    case DateTime.from_iso8601(text) do
      {:ok, datetime, _offset} -> DateTime.truncate(datetime, :second)
      _ -> nil
    end
  end

  # Sources that send no offset document their times as UTC.
  defp naive(text) do
    case NaiveDateTime.from_iso8601(text) do
      {:ok, naive} -> naive |> DateTime.from_naive!("Etc/UTC") |> DateTime.truncate(:second)
      _ -> nil
    end
  end

  defp date(text) do
    case Date.from_iso8601(text) do
      {:ok, date} -> DateTime.new!(date, ~T[00:00:00])
      _ -> nil
    end
  end

  defp rfc822(text) do
    with [_, day, month, year, hour, minute | rest] <- Regex.run(@rfc822, text),
         month when is_integer(month) <- @months[String.downcase(month)],
         {:ok, date} <- Date.new(int(year), month, int(day)),
         {:ok, time} <- Time.new(int(hour), int(minute), rest |> Enum.at(0) |> int()) do
      date
      |> DateTime.new!(time)
      |> DateTime.add(-offset(Enum.at(rest, 1)), :second)
    else
      _ -> nil
    end
  end

  defp offset(<<sign, hours::binary-size(2), minutes::binary-size(2)>>) when sign in [?+, ?-] do
    seconds = int(hours) * 3600 + int(minutes) * 60
    if sign == ?-, do: -seconds, else: seconds
  end

  defp offset(_), do: 0

  defp int(value) when value in [nil, ""], do: 0
  defp int(value), do: String.to_integer(value)
end
