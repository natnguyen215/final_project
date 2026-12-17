# Migrations

`001_app_schema.sql` runs automatically every time the `web` container
starts (`python manage.py migrate`).  It is idempotent and safe to apply
to an already-initialized database.  It creates any missing base tables
(`users`, `tweets`, `credentials`), `search_terms` (the `pg_trgm`
vocabulary behind the `/search` suggestions), the required extensions and
the tweet/user sequences, so it never builds a heavy index.

`search_terms` is only filled when `tweets` holds at most 1000 rows, i.e.
on the small development fixtures.  On the large twitter database the
vocabulary is built once by hand, so startup never scans the tweets table.

A freshly created database additionally runs
`services/pg_normalized_batch/schema-app.sql` and
`services/pg_normalized_batch/fixtures.sql` through the postgres
entrypoint.  Those add the primary keys, the application indexes and a
tiny fixture dataset (3 users, 3 tweets).

## Environment variables

`services/web/project/config.py` reads:

* `DATABASE_URL` - SQLAlchemy connection string (default `sqlite://`)
* `APP_FOLDER` - absolute path of the flask app (default: the `web` dir)
* `SECRET_KEY` - flask session secret (default `dev-secret-key`)
* `SQL_HOST`, `SQL_PORT`, `DATABASE` - used by the entrypoints to wait
  for postgres before running the migrations

## Existing large twitter database

The project is meant to run against the existing
`twitter_postgres_indexes` database (~31.5M tweets).  Point the `web`
service at it by overriding `DATABASE_URL`, e.g.

    DATABASE_URL=postgresql://postgres:pass@host:5432/twitter_postgres_indexes

Then run the following **once**, manually, after the duplicate
`id_tweets` rows have been removed (the batch loader can insert the same
tweet more than once):

    psql twitter_postgres_indexes -f services/pg_normalized_batch/schema-app.sql

This creates the `credentials` table, the sequences, the primary keys,
the `created_at` index and the RUM index used by `/search`.  Do not let
the automatic migration build these on the large database; keep that as
an explicit manual step.

Loading test data into an empty database is also a manual step, e.g.

    pg_dump -t users -t tweets twitter_postgres_indexes | psql target

## Large database migrations

`production-manual.sql` in this directory is applied by hand, once, to the
existing large twitter database.  It is additive, idempotent and uses
`CREATE INDEX CONCURRENTLY`; see `DEPLOY.md` for the exact commands and the
disk/time requirements.
