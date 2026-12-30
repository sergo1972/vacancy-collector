defmodule VacancyCollector.RSS do
  @moduledoc """
  Reads the items of an RSS 2.0 feed.

  Built on the SAX parser that ships with OTP. Unlike `:xmerl_scan` it does not
  create an atom for every tag name, so a hostile feed cannot exhaust the atom
  table, and `:disallow_entities` rejects documents that declare entities
  (the "billion laughs" attack and external entities).
  """

  @type item :: %{optional(String.t()) => [String.t()]}

  @doc """
  Returns the items as maps from a tag name to the list of its text values.

  A list, because a tag such as `category` may repeat inside one item.
  """
  @spec items(binary()) :: {:ok, [item()]} | {:error, term()}
  def items(xml) when is_binary(xml) do
    state = %{path: [], item: nil, text: [], items: [], rss?: false}

    options = [
      :disallow_entities,
      event_fun: &event/3,
      event_state: state,
      external_entities: :none
    ]

    case :xmerl_sax_parser.stream(xml, options) do
      {:ok, %{rss?: true, items: items}, _rest} -> {:ok, Enum.reverse(items)}
      {:ok, _state, _rest} -> {:error, :not_rss}
      {_tag, _location, reason, _tags, _state} -> {:error, {:invalid_xml, reason}}
      other -> {:error, {:invalid_xml, other}}
    end
  end

  defp event({:startElement, _uri, name, _qname, _attrs}, _loc, state) do
    name = List.to_string(name)
    state = %{state | path: [name | state.path], text: []}

    case state.path do
      ["rss"] -> %{state | rss?: true}
      ["item" | _] -> %{state | item: %{}}
      _ -> state
    end
  end

  defp event({:characters, chars}, _loc, %{item: %{}} = state),
    do: %{state | text: [state.text, chars]}

  defp event({:endElement, _uri, _name, _qname}, _loc, %{path: [name | rest]} = state) do
    state = %{state | path: rest}

    case {name, rest} do
      {"item", _} ->
        %{state | item: nil, items: [state.item | state.items]}

      {_, ["item" | _]} ->
        value = state.text |> List.flatten() |> List.to_string() |> String.trim()
        %{state | item: Map.update(state.item, name, [value], &(&1 ++ [value])), text: []}

      _ ->
        state
    end
  end

  defp event(_event, _loc, state), do: state
end
