# Flask on Docker

[![Development Build](https://github.com/natnguyen215/flask-on-docker/actions/workflows/python-app.yml/badge.svg)](https://github.com/natnguyen215/flask-on-docker/actions/workflows/python-app.yml)

A Twitter clone built with Flask, PostgreSQL, Gunicorn and Nginx.  Accounts
and passwords live in `credentials`, messages are rows of the `tweets` table,
and the home feed, login, account creation, posting and full text search all
run against those tables.

`/search` uses a RUM index for relevance ordering, `ts_headline` highlighting
and a `pg_trgm` vocabulary for spelling suggestions.  Every query is
parameterized.

## Demo

![Flask on Docker demo](demo.gif)

## Environment setup

Development reads the committed `.env.dev`; it contains no secrets and needs
no setup.

Production reads two files in the repository root:

### `.env.prod`

```text
FLASK_APP=project/__init__.py
FLASK_DEBUG=0
DATABASE_URL=postgresql://USER:PASSWORD@HOST:5432/DBNAME
SQL_HOST=HOST
SQL_PORT=5432
DATABASE=postgres
APP_FOLDER=/home/app/web
SECRET_KEY=<random string, 32+ bytes>
```

### `.env.prod.db`

```text
POSTGRES_USER=
POSTGRES_PASSWORD=
POSTGRES_DB=
```

`.env.prod.db` is excluded from version control.  Keep `.env.prod` out of git
as well.  `DEPLOY.md` documents the production setup in more detail, including
running against the existing large twitter database.

## Running the application

### 1. Clone the repository

```bash
git clone https://github.com/natnguyen215/flask-on-docker.git
cd flask-on-docker
```

### 2. Build and start the production services

```bash
docker compose -f docker-compose.prod.yml up -d --build
```

### 3. Open the application

On the server, the application is available at:

```text
http://localhost:1143
```

If using a server, portforwarding will need to be done.

The routes are:

| route | purpose |
|---|---|
| `/` | the 20 most recent messages, with newer/older links |
| `/login`, `/logout` | log in and clear the session |
| `/create_account` | register, with duplicate-username and mismatch errors |
| `/create_message` | post a message (login required) |
| `/search` | RUM full text search, relevance ordering, highlighting, suggestions |

The tutorial's `/upload` and `/media/<filename>` routes are still present.

### 4. Check static files

The example static file is available at:

```text
http://localhost:1143/static/hello.txt
```

### 5. Stop the application

```bash
docker compose -f docker-compose.prod.yml down
```

The named volumes keep the database.

## Development

To build and run the development version:

```bash
docker compose up -d --build
```

The schema and the fixtures (3 users, 3 tweets) are loaded into the
`postgres17_data` volume the first time the `db` service starts, and the `web`
service applies `services/migrations/001_app_schema.sql` on every start.  There
is no `create_db` step.

Run the end to end test suite against it with:

```bash
bash test.sh
```

Stop the development containers with:

```bash
docker compose down
```

The named volume keeps the database.

The GitHub Actions workflow builds both the development and the production
Docker configurations, brings the containers up and runs `test.sh` and
`test-prod.sh`.
