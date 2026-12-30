import Config

config :vacancy_collector,
  ecto_repos: [VacancyCollector.Repo],
  generators: [timestamp_type: :utc_datetime_usec],
  # A vacancy that no source has shown for this many days is closed.
  stale_after_days: 30,
  # Extra options for Req. Tests put a stub here.
  req_options: []

config :vacancy_collector, VacancyCollector.Repo, migration_timestamps: [type: :utc_datetime_usec]

config :vacancy_collector, VacancyCollectorWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [formats: [json: VacancyCollectorWeb.ErrorJSON], layout: false]

# The sources change slowly and ask not to be polled often, so each one is read
# every six hours, at its own minute.
config :vacancy_collector, Oban,
  repo: VacancyCollector.Repo,
  queues: [sources: 3, maintenance: 1],
  plugins: [
    {Oban.Plugins.Pruner, max_age: 7 * 24 * 60 * 60},
    {Oban.Plugins.Lifeline, rescue_after: :timer.minutes(10)},
    {Oban.Plugins.Cron,
     crontab: [
       {"3 */6 * * *", VacancyCollector.Workers.FetchSource, args: %{source: "habr_career"}},
       {"11 */6 * * *", VacancyCollector.Workers.FetchSource, args: %{source: "remotive"}},
       {"19 */6 * * *", VacancyCollector.Workers.FetchSource, args: %{source: "remote_ok"}},
       {"27 */6 * * *", VacancyCollector.Workers.FetchSource, args: %{source: "arbeitnow"}},
       {"35 */6 * * *", VacancyCollector.Workers.FetchSource, args: %{source: "jobicy"}},
       {"43 */6 * * *", VacancyCollector.Workers.FetchSource,
        args: %{source: "we_work_remotely"}},
       {"55 3 * * *", VacancyCollector.Workers.CloseStale}
     ]}
  ]

config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :source]

config :phoenix, :json_library, JSON
config :postgrex, :json_library, JSON

import_config "#{config_env()}.exs"
