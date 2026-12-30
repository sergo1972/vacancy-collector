defmodule VacancyCollectorWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :vacancy_collector

  if code_reloading? do
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]
  plug VacancyCollectorWeb.Router
end
