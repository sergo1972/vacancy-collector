defmodule VacancyCollector.Repo.Migrations.CreateTables do
  use Ecto.Migration

  def up do
    execute "CREATE EXTENSION IF NOT EXISTS pg_trgm"

    # One row per real vacancy, whatever number of boards it is posted on.
    create table(:vacancies) do
      add :fingerprint, :string, null: false, size: 64
      add :title, :text, null: false
      add :company, :text, null: false
      add :location, :text
      add :description, :text
      add :remote, :boolean, null: false, default: false
      add :salary_min, :bigint
      add :salary_max, :bigint
      add :salary_currency, :text
      add :salary_period, :text
      add :salary_text, :text
      add :tags, {:array, :text}, null: false, default: []
      add :published_at, :utc_datetime
      add :last_seen_at, :utc_datetime_usec, null: false
      add :closed_at, :utc_datetime_usec

      timestamps()
    end

    # Unique only among open vacancies: when a company repeats an old ad after a
    # long break, it is a new vacancy and must appear in the feed again.
    create unique_index(:vacancies, [:fingerprint], where: "closed_at IS NULL")
    create index(:vacancies, [:last_seen_at], where: "closed_at IS NULL")
    create index(:vacancies, [:tags], using: :gin)

    execute """
    CREATE INDEX vacancies_search_index ON vacancies
    USING gin ((title || ' ' || company) gin_trgm_ops)
    """

    # One row per advert on a board.
    create table(:postings) do
      add :vacancy_id, references(:vacancies, on_delete: :delete_all), null: false
      add :source, :text, null: false
      add :external_id, :text, null: false
      add :url, :text, null: false
      add :location, :text
      add :published_at, :utc_datetime
      add :last_seen_at, :utc_datetime_usec, null: false

      timestamps()
    end

    create unique_index(:postings, [:source, :external_id])
    create index(:postings, [:vacancy_id])

    # History of the fetches, to see at a glance which source is broken.
    create table(:fetch_runs) do
      add :source, :text, null: false
      add :status, :text, null: false
      add :fetched, :integer, null: false, default: 0
      add :skipped, :integer, null: false, default: 0
      add :new_vacancies, :integer, null: false, default: 0
      add :new_postings, :integer, null: false, default: 0
      add :duration_ms, :integer
      add :error, :text

      timestamps(updated_at: false)
    end

    create index(:fetch_runs, [:source, :id])
  end

  def down do
    drop table(:fetch_runs)
    drop table(:postings)
    drop table(:vacancies)
  end
end
