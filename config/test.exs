import Config

config :vacancy_collector, VacancyCollector.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("POSTGRES_HOST", "localhost"),
  database: "vacancy_collector_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

config :vacancy_collector, VacancyCollectorWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: String.duplicate("test-only-", 7),
  server: false

config :vacancy_collector, Oban, testing: :manual

# No test may reach the network: every request goes to a stub.
config :vacancy_collector,
  req_options: [
    plug: {Req.Test, VacancyCollector.HTTP},
    # Failed requests are repeated in tests too, only without the pause.
    retry_delay: fn _attempt -> 0 end
  ]

config :logger, level: :warning
config :phoenix, :plug_init_mode, :runtime
