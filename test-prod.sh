#!/usr/bin/env bash
set -euxo pipefail

# Smoke test for the production stack.
#
# Everything runs in an isolated compose project with its own volumes, dummy
# credentials, an empty database and a free port, so the real production
# environment files and database are never touched.

project="prodtest_$$"
port=$(python3 -c 'import socket; s=socket.socket(); s.bind(("",0)); print(s.getsockname()[1]); s.close()')
url="http://localhost:$port"

tmp=$(mktemp -d)
cookies=$(mktemp)
compose=(docker compose -p "$project" -f docker-compose.prod.yml)

psql() { "${compose[@]}" exec -T db psql -U hello_flask -d hello_flask_prod \
    -tA -v ON_ERROR_STOP=1 "$@"; }

on_exit() {
    status=$?
    if [ "$status" -ne 0 ]; then
        echo "test-prod.sh failed with status $status"
        "${compose[@]}" logs --no-color || true
    fi
    "${compose[@]}" down --volumes --remove-orphans || true
    rm -f "$cookies"
    rm -rf "$tmp"
    exit "$status"
}
trap on_exit EXIT

cat > "$tmp/web.env" <<EOF
FLASK_APP=project/__init__.py
FLASK_DEBUG=0
DATABASE_URL=postgresql://hello_flask:hello_flask@db:5432/hello_flask_prod
SQL_HOST=db
SQL_PORT=5432
DATABASE=postgres
APP_FOLDER=/home/app/web
SECRET_KEY=prod-test-secret
EOF

cat > "$tmp/db.env" <<EOF
POSTGRES_USER=hello_flask
POSTGRES_PASSWORD=hello_flask
POSTGRES_DB=hello_flask_prod
EOF

export WEB_ENV_FILE="$tmp/web.env"
export DB_ENV_FILE="$tmp/db.env"
export PROD_PORT="$port"

code() { curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$@"; }

"${compose[@]}" up --build -d

# wait for the server, but stop retrying as soon as it answers at all
for _ in $(seq 1 90); do
    if [ "$(code "$url/")" != "000" ]; then
        break
    fi
    sleep 2
done
[ "$(code "$url/")" = "200" ]

# ---------------------------------------------------------- migrations
[ "$(psql -c "SELECT count(*) FROM credentials;")" = "0" ]

# -------------------------------------------------------------- routes
[ "$(code "$url/login")" = "200" ]
[ "$(code "$url/create_account")" = "200" ]
[ "$(code "$url/search?query=hello")" = "200" ]

# ------------------------------------------------------------- session
name="tester$$"
curl -fsS -c "$cookies" -b "$cookies" --max-time 10 \
    -d "username=$name&password=secret&password2=secret" \
    "$url/create_account" > /dev/null
[ "$(curl -s -o /dev/null -w '%{http_code}' -b "$cookies" --max-time 10 \
    "$url/create_message")" = "200" ]
