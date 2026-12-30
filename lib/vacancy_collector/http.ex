defmodule VacancyCollector.HTTP do
  @moduledoc "Downloads one page of a source."

  @user_agent "vacancy-collector/0.1 (demo project)"

  @doc """
  Returns the raw body of a successful response.

  Temporary failures (timeouts, 429, 5xx) are repeated twice inside this call.
  If the source is still down, Oban tries the whole job again later.
  """
  @spec get(VacancyCollector.Source.page()) :: {:ok, binary()} | {:error, term()}
  def get(%{url: url, params: params}) do
    [
      url: url,
      params: params,
      headers: [user_agent: @user_agent],
      decode_body: false,
      retry: :transient,
      max_retries: 2,
      receive_timeout: 20_000
    ]
    |> Keyword.merge(Application.get_env(:vacancy_collector, :req_options, []))
    |> Req.get()
    |> case do
      {:ok, %Req.Response{status: 200, body: body}} -> {:ok, body}
      {:ok, %Req.Response{status: status}} -> {:error, {:http_status, status}}
      {:error, exception} -> {:error, {:request_failed, Exception.message(exception)}}
    end
  end
end
