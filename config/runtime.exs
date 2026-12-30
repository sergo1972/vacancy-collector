import Config

if System.get_env("PHX_SERVER") do
  config :vacancy_collector, VacancyCollectorWeb.Endpoint, server: true
end

# Req does not read this variable itself.
if proxy = config_env() != :test && System.get_env("HTTPS_PROXY") do
  %URI{host: host, port: port} = URI.parse(proxy)

  config :vacancy_collector,
    req_options: [connect_options: [proxy: {:http, host, port, []}]]
end

if config_env() == :prod do
  database_url = System.get_env("DATABASE_URL") || raise "DATABASE_URL is missing"

  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise "SECRET_KEY_BASE is missing. Generate one with: mix phx.gen.secret"

  config :vacancy_collector, VacancyCollector.Repo,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE", "10"))

  config :vacancy_collector, VacancyCollectorWeb.Endpoint,
    url: [host: System.get_env("PHX_HOST", "localhost"), port: 443, scheme: "https"],
    http: [ip: {0, 0, 0, 0}, port: String.to_integer(System.get_env("PORT", "4000"))],
    secret_key_base: secret_key_base
end
