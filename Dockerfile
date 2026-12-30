FROM elixir:1.19-otp-28 AS build
WORKDIR /app
ENV MIX_ENV=prod
RUN mix local.hex --force && mix local.rebar --force
COPY mix.exs mix.lock ./
COPY config/config.exs config/prod.exs config/
RUN mix deps.get --only prod && mix deps.compile
COPY config/runtime.exs config/
COPY priv priv
COPY lib lib
RUN mix release

# The slim variant of the same image: its system libraries match the build and
# nothing has to be installed. It only lacks the root certificates for HTTPS.
FROM elixir:1.19-otp-28-slim
COPY --from=build /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/
ENV LANG=C.UTF-8 PHX_SERVER=true
WORKDIR /app
COPY --from=build --chown=nobody:root /app/_build/prod/rel/vacancy_collector ./
USER nobody
EXPOSE 4000
CMD ["sh", "-c", "bin/vacancy_collector eval 'VacancyCollector.Release.migrate()' && exec bin/vacancy_collector start"]
