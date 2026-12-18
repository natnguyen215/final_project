# Deployment and rubric notes

Companion to the project `README.md`.  All commands assume the repository
root as the working directory.

## Environment variables

Development uses the committed `.env.dev` (it contains no secrets):

    FLASK_APP=project/__init__.py
    FLASK_DEBUG=1
    DATABASE_URL=postgresql://hello_flask:hello_flask@db:5432/hello_flask_dev
    SQL_HOST=db
    SQL_PORT=5432
    DATABASE=postgres
    APP_FOLDER=/usr/src/app
    SECRET_KEY=dev-secret-key

Production uses two files that are *not* committed (`.env.prod.db` is already
gitignored; keep `.env.prod` out of git as well):

    # .env.prod
    FLASK_APP=project/__init__.py
    FLASK_DEBUG=0
    DATABASE_URL=postgresql://USER:PASSWORD@HOST:5432/DBNAME
    SQL_HOST=HOST
    SQL_PORT=5432
    DATABASE=postgres
    APP_FOLDER=/home/app/web
    SECRET_KEY=<random string, 32+ bytes>

    # .env.prod.db
    POSTGRES_USER=hello_flask
    POSTGRES_PASSWORD=<random string>
    POSTGRES_DB=hello_flask_prod

When the bundled `db` service is used, `DATABASE_URL` must name the same
user/password/database as `.env.prod.db`.

## Commands

Development:

    docker compose up --build -d      # http://localhost:1143
    bash test.sh                      # full end-to-end suite
    bash test-prod.sh                 # production stack smoke test
    docker compose down               # the postgres17_data volume is kept

Production:

    docker compose -f docker-compose.prod.yml up -d --build
    docker compose -f docker-compose.prod.yml logs -f web
    docker compose -f docker-compose.prod.yml down   # postgres_data_prod is kept

When production should talk to a database that already runs in its own
compose project, use `docker-compose.existing.yml` instead.  It starts only
`web` and `nginx`, attaches them to that database's network and never runs a
migration:

    DATABASE_URL=... SQL_HOST=... EXISTING_DB_NETWORK=... \
        docker compose -f docker-compose.existing.yml up -d

nginx publishes port 1143 and proxies to gunicorn (`web:5000`).  The database
is PostgreSQL 17 with PostGIS, `rum` and `pg_trgm`
(`services/pg_normalized_batch/Dockerfile.prod`).

## The existing large twitter database

The "at least 1,000,000 rows in two tables" requirement is met by the existing
`twitter_postgres_indexes` database (31.5M tweets).  Do not reload, duplicate,
stop, reformat or mount it.  Apply the additive migration once, by hand:

    psql "postgresql://postgres:PASSWORD@HOST:5432/twitter_postgres_indexes" \
        -v ON_ERROR_STOP=1 -f services/migrations/production-manual.sql

Then point production at it and start:

    # .env.prod
    DATABASE_URL=postgresql://postgres:PASSWORD@HOST:5432/twitter_postgres_indexes
    SQL_HOST=HOST
    SQL_PORT=5432

    docker compose -f docker-compose.prod.yml up -d

The bundled `db` service is then unused; it keeps its own volume and can be
left as-is.

`production-manual.sql` is idempotent and additive (no `DROP`, no `TRUNCATE`,
no table rewrite).  It creates `credentials`, `search_terms` and the two id
sequences (seeded above the existing `MAX(id_users)`/`MAX(id_tweets)`), and
builds every index the application needs.

### Expensive operations

`CREATE INDEX CONCURRENTLY` cannot run inside a transaction block, so the file
is applied with `psql -f` (autocommit).  Costs on 31.5M tweets:

| statement | time | disk |
|---|---|---|
| `tweets_text_rum_idx` (RUM) | tens of minutes | a few GB |
| `search_terms` vocabulary build | 1-2 minutes | ~100 MB |
| `tweets_created_at_idx` | ~1 minute | ~700 MB |

Raise the maintenance resources first, for example:

    PGOPTIONS='-c maintenance_work_mem=2GB -c max_parallel_maintenance_workers=4' \
        psql "postgresql://..." -f services/migrations/production-manual.sql

and check free space (`df -h`) before starting.  The spelling vocabulary is
only built by hand; the automatic migration
(`services/migrations/001_app_schema.sql`) runs on every container start but
skips the build whenever `tweets` holds more than 1000 rows, so it never scans
the large table.

`production-manual.sql` is preserved exactly as it was originally applied, so
the vocabulary it inserts uses the `english` configuration and therefore holds
stemmed lexemes.  The application and the development fixtures build the
vocabulary with `simple` instead, so that suggestions are real words.  Making
an already-migrated database match is a separate manual step.  It touches only
`search_terms`, which is read solely by `/search`, so the site can stay up:

    DELETE FROM search_terms;
    INSERT INTO search_terms (word)
    SELECT word FROM ts_stat($$SELECT to_tsvector('simple', text) FROM tweets$$)
    ON CONFLICT DO NOTHING;

Run those two statements against the large database once, through `psql`:
the vocabulary build reads every tweet, so see the timing table above.

## Rubric checklist

* **Task 0** - `docker-compose.yml` (web + db) and `docker-compose.prod.yml`
  (web + db + nginx), both start with one `up`; named volumes keep the data;
  schema in `services/pg_normalized_batch/schema.sql` (+ `schema-app.sql`)
  with the three application tables (`users`, `tweets`, `credentials`),
  primary keys, `UNIQUE(username)` and an index for every query;
  `>= 1e6` rows in `tweets`/`tweet_tags` from the existing database;
  `.github/workflows/python-app.yml` builds the containers, brings them up
  and runs `test.sh`.
* **Task 1** `/` - the 20 most recent tweets, `created_at DESC` with an
  `id_tweets` tiebreaker for deterministic paging, links to newer/older pages.
* **Task 2** `/login` - `type=password`, an error message on bad credentials,
  redirect to `/` on success; `/logout` clears the session.
* **Task 3** `/create_account` - duplicate-username and password-mismatch
  errors, `werkzeug` password hashing.
* **Task 4/5** `/create_message` - login required, ids from the sequences,
  the message appears on `/` immediately.
* **Task 6** `/search` - RUM index with `<=>` distance ordering (most relevant
  first), `ts_headline` highlighting with `<mark>`, 20 results per page.
* **Task 7** - `pg_trgm` suggestions from the indexed `search_terms`
  vocabulary when a page-1 search returns nothing.
* Every query is parameterized and highlighted tweet text is HTML-escaped.

## Manual verification still worth doing

1. `docker compose up --build -d` from a clean clone and open
   <http://localhost:1143> in a browser (the suite only uses curl).
2. Register, log in, post a message, search for it, click through both pages.
3. Run `bash test.sh` twice in a row against the persistent development
   database (it uses unique usernames/messages, so it must stay green).
4. On a copy of the large database, run `production-manual.sql` and check the
   `/` and `/search` response times with `EXPLAIN (ANALYZE, BUFFERS)`.
5. Confirm that a query only matching tweets on a later page shows no
   suggestions (they are computed for page 1 only).
