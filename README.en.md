# Vacancy Collector

[По-русски](README.md)

A service in Elixir, Phoenix and PostgreSQL. Every six hours it reads vacancies from six open sources, merges the duplicates and serves the new ones over an HTTP API.

This is a demo project for a portfolio. It has never run in production and has no users. Written with the help of Claude Code.

## Quick start

Docker is all you need:

```sh
docker compose up --build -d
docker compose exec app bin/vacancy_collector rpc "VacancyCollector.Release.fetch_all()"
curl "http://localhost:4000/api/v1/vacancies?q=elixir"
```

The second command reads the sources right away; without it the first fetch happens on schedule.

Without Docker you need Elixir 1.18+ and PostgreSQL on `localhost` with user `postgres` and password `postgres`:

```sh
mix setup
mix collector.fetch   # read the sources now
mix phx.server        # http://localhost:4000
```

## API

| Request | Returns |
|---|---|
| `GET /api/v1/vacancies` | Open vacancies |
| `GET /api/v1/vacancies/:id` | One vacancy with the full description |
| `GET /api/v1/sources` | Sources and the result of the last fetch |
| `GET /health` | Whether the service and its database are alive |

Parameters of the list: `after` and `before` (ids), `limit` (1 to 100, 50 by default), `q` (words from the title, company or tags, all must match), `source`, `tag`, `remote`.

To get only what is new, keep `meta.after` from the answer and send it next time. When there is nothing new, `meta.after` stays the same.

## Design decisions

**Duplicates are matched strictly.** Company and title are brought to one form (`Sr. Back-end Engineer (m/f/d)` equals `Senior Backend Engineer`) and hashed. There is no fuzzy matching on purpose: a missed duplicate is one extra line in the feed, a false match hides a real vacancy.

**Writes are serialized by an advisory lock.** Clients ask for "everything after id 120". Ids are handed out before the commit, so with two parallel fetches vacancy 122 can become visible before 121. A client would remember 122 and never see 121. With the lock ids appear in order. Fetches are rare and short, so the wait is negligible.

**Pages go by id, not by offset.** With `OFFSET` new rows shift the pages, and some records repeat or get lost.

**A fingerprint is unique only among open vacancies.** A vacancy not seen on any board for 30 days is closed. If the company posts it again, it comes to the feed as a new one.

**An empty answer is a failure.** If a board changes its format or returns a maintenance page, the fetch is marked `failed`, not "0 vacancies, all good".

**Sources do no HTTP.** A source module only says which pages to request and how to read the answer, so every parser is a pure function tested against a saved response.

## Sources

[Habr Career](https://career.habr.com), [Remotive](https://remotive.com), [Remote OK](https://remoteok.com), [Arbeitnow](https://www.arbeitnow.com), [Jobicy](https://jobicy.com), [We Work Remotely](https://weworkremotely.com). All are open without a key. Every posting in the API links back to the board, as their terms ask.

## Tests

```sh
mix test        # tests
mix precommit   # compiler warnings, formatting, Credo and tests
```

Tests never touch the network. There are tests of parallel writes with real transactions and an API test over a real socket.

## Known limits

- A recruiting agency may look for two people with the same title for different clients. These adverts merge into one vacancy; both links are kept.
- If a board edits an advert, the database keeps the first version.
- Remotive salaries are stored as text, because employers type them freely.
- There is no authentication or rate limiting. Add them, or put a proxy in front, before exposing the service.
