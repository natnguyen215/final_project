#!/usr/bin/env bash
set -euxo pipefail

compose=(docker compose -p natnguyen_finaltest)
url=http://localhost:1143

"${compose[@]}" up --build -d

flake8 services/web/project

curl -fsS --retry 10 --retry-connrefused --max-time 10 "$url/"

curl -fsS "$url/login"
curl -fsS "$url/create_account"
curl -fsS "$url/search"
curl -fsS "$url/search?query=coronavirus"
curl -fsS "$url/search?query=hello+world"
curl -fsS "$url/search?query=coronavirs"

"${compose[@]}" exec -T db \
    psql -U hello_flask -d hello_flask_dev \
    -v ON_ERROR_STOP=1 \
    -c 'SELECT * FROM users LIMIT 1;' \
    -c 'SELECT * FROM tweets LIMIT 1;' \
    -c '\dx'
