#!/usr/bin/env bash
set -euxo pipefail

compose=(docker compose -p natnguyen_finaltest)
url=http://localhost:1143
cookies=$(mktemp)

"${compose[@]}" up --build -d

flake8 services/web/project

for _ in $(seq 1 60); do
    curl -fsS --max-time 5 "$url/" > /dev/null 2>&1 && break
    sleep 2
done

curl -fsS --max-time 10 "$url/"

curl -fsS "$url/login"
curl -fsS "$url/create_account"
curl -fsS "$url/search"
curl -fsS "$url/search?query=coronavirus"
curl -fsS "$url/search?query=hello+world"
curl -fsS "$url/search?query=coronavirs"

curl -fsS -c "$cookies" -b "$cookies" -X POST \
    -d "username=tester&password=secret&password2=secret" \
    "$url/create_account"

curl -fsS -c "$cookies" -b "$cookies" -X POST \
    -d "username=tester&password=secret" "$url/login"

curl -fsS -c "$cookies" -b "$cookies" "$url/logout"

curl -fsS -c "$cookies" -b "$cookies" -X POST \
    -d "username=tester&password=secret" "$url/login"

curl -fsS -c "$cookies" -b "$cookies" -X POST \
    -d "text=hello+from+the+test+suite" "$url/create_message"

curl -fsS -c "$cookies" -b "$cookies" "$url/" \
    | grep "hello from the test suite" > /dev/null

curl -fsS "$url/search?query=hello" | grep "<mark>" > /dev/null

curl -fsS "$url/?page=2"
curl -fsS "$url/search?query=hello&page=2"

"${compose[@]}" exec -T db \
    psql -U hello_flask -d hello_flask_dev \
    -v ON_ERROR_STOP=1 \
    -c 'SELECT * FROM users LIMIT 1;' \
    -c 'SELECT * FROM tweets LIMIT 1;' \
    -c 'SELECT * FROM credentials LIMIT 1;' \
    -c '\dx'
