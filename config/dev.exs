import Config

config :vacancy_collector, VacancyCollector.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "vacancy_collector_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

config :vacancy_collector, VacancyCollectorWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: String.to_integer(System.get_env("PORT", "4000"))],
  check_origin: false,
  code_reloader: true,
  debug_errors: false,
  # Only for local development. Production reads SECRET_KEY_BASE.
  secret_key_base: String.duplicate("dev-only-", 8)

config :logger, :default_formatter, format: "[$level] $message\n"

config :phoenix, :stacktrace_depth, 20
config :phoenix, :plug_init_mode, :runtime
