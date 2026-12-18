#!/usr/bin/env bash
set -euxo pipefail

if [ -n "${FRESH_TEST:-}" ]; then
    project="fresh_$$"
    port=$(python3 -c 'import socket; s=socket.socket(); s.bind(("",0)); print(s.getsockname()[1]); s.close()')
    export WEB_PORT="$port"
    compose=(docker compose -p "$project")
    url="http://localhost:$port"
else
    compose=(docker compose -p natnguyen_finaltest)
    url=http://localhost:1143
fi

cookies=$(mktemp)
suffix=$$
token="zz$suffix"
name="tester$suffix"

on_exit() {
    status=$?
    if [ "$status" -ne 0 ]; then
        echo "test.sh failed with status $status"
        "${compose[@]}" logs --no-color || true
    fi
    if [ -n "${FRESH_TEST:-}" ]; then
        "${compose[@]}" down --volumes --remove-orphans || true
    fi
    rm -f "$cookies"
    exit "$status"
}
trap on_exit EXIT

code() { curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$@"; }
auth() { curl -s -o /dev/null -w '%{http_code}' --max-time 10 \
    -c "$cookies" -b "$cookies" "$@"; }
psql() { "${compose[@]}" exec -T db psql -U hello_flask -d hello_flask_dev \
    -tA -v ON_ERROR_STOP=1 "$@"; }

"${compose[@]}" up --build -d

flake8 services/web/project

# wait for the server, but stop retrying as soon as it answers at all
for _ in $(seq 1 90); do
    if [ "$(code "$url/")" = "200" ]; then
        break
    fi
    sleep 2
done
[ "$(code "$url/")" = "200" ]

# ------------------------------------------------- schema and indexes
[ "$(psql -c "SELECT count(*) FROM pg_extension WHERE extname IN ('rum','pg_trgm');")" = "2" ]
[ "$(psql -c "SELECT count(*) FROM pg_indexes WHERE indexname IN ('tweets_text_rum_idx','search_terms_word_trgm_idx');")" = "2" ]
psql -c "SELECT id_users FROM users LIMIT 1;
         SELECT id_tweets, id_users, created_at, text FROM tweets LIMIT 1;
         SELECT id_users, username FROM credentials LIMIT 1;" > /dev/null

# -------------------------------------------------------- anonymous
[ "$(code "$url/")" = "200" ]
[ "$(code "$url/search")" = "200" ]
[ "$(code "$url/login")" = "200" ]
[ "$(code "$url/create_account")" = "200" ]
[ "$(code "$url/create_message")" = "302" ]
[ "$(code -X POST -d "text=nope$suffix" "$url/create_message")" = "302" ]
[[ "$(curl -fsS --max-time 10 "$url/")" != *"nope$suffix"* ]]

# ------------------------------------------------------- sql injection
# user input must reach postgres as bind parameters, never as sql text
[[ "$(curl -fsS -c "$cookies" -b "$cookies" --max-time 10 \
    -d "username=x'&password=x" "$url/login")" == *"Incorrect"* ]]
[ "$(auth "$url/create_message")" = "302" ]

[ "$(code --get --data-urlencode "query=coronavirus'" "$url/search")" = "200" ]
[ "$(code --get --data-urlencode "query=x'; DROP TABLE tweets; --" "$url/search")" = "200" ]
[ "$(psql -c "SELECT count(*) FROM pg_tables WHERE tablename = 'tweets';")" = "1" ]

# ------------------------------------- accounts, sessions, validation
[[ "$(curl -fsS -L -c "$cookies" -b "$cookies" --max-time 10 \
    -d "username=$name&password=secret&password2=secret" \
    "$url/create_account")" == *"Messages"* ]]
[[ "$(curl -fsS -c "$cookies" -b "$cookies" --max-time 10 \
    -d "username=$name&password=secret&password2=secret" \
    "$url/create_account")" == *"already taken"* ]]
[[ "$(curl -fsS -c "$cookies" -b "$cookies" --max-time 10 \
    -d "username=other$suffix&password=secret&password2=nope" \
    "$url/create_account")" == *"do not match"* ]]

[ "$(auth "$url/logout")" = "302" ]
[ "$(auth "$url/create_message")" = "302" ]

[[ "$(curl -fsS -c "$cookies" -b "$cookies" --max-time 10 \
    -d "username=$name&password=wrong" "$url/login")" == *"Incorrect"* ]]
[ "$(auth "$url/create_message")" = "302" ]

curl -fsS -c "$cookies" -b "$cookies" --max-time 10 \
    -d "username=$name&password=secret" "$url/login"
[ "$(auth "$url/create_message")" = "200" ]

# --------------------------------------- messages and 20-per-page paging
curl -fsS -c "$cookies" -b "$cookies" --max-time 10 \
    --data-urlencode "text=xss$suffix alert <b>alert</b>" \
    "$url/create_message" > /dev/null

for i in $(seq 1 21); do
    curl -fsS -c "$cookies" -b "$cookies" --max-time 10 \
        -d "text=$token-$i" "$url/create_message" > /dev/null
done

home=$(curl -fsS --max-time 10 "$url/")
[[ "$home" == *"$token-21<"* ]]
[[ "$home" == *"$token-2<"* ]]
[[ "$home" != *"$token-1<"* ]]
[[ "$(curl -fsS --max-time 10 "$url/?page=2")" == *"$token-1<"* ]]

# ------------------------------------ search: relevance and highlighting
hit=$(curl -fsS --max-time 10 "$url/search?query=coronavirus")
[[ "$hit" == *"<mark>coronavirus</mark>"* ]]
[[ "$hit" != *"Did you mean"* ]]

multi=$(curl -fsS --max-time 10 "$url/search?query=hello+world")
[[ "$multi" == *"<mark>hello</mark>"* ]]
[[ "$multi" == *"from alice"* ]]

marked=$(curl -fsS --max-time 10 "$url/search?query=alert")
[[ "$marked" == *"<mark>alert</mark>"* ]]
[[ "$marked" != *"<b>"* ]]

s1=$(curl -fsS --max-time 10 "$url/search?query=$token")
[[ "$s1" == *"</mark>-21</p>"* ]]
[[ "$s1" != *"</mark>-1</p>"* ]]
[[ "$(curl -fsS --max-time 10 "$url/search?query=$token&page=2")" == *"</mark>-1</p>"* ]]

# --------------------------------------------------- spelling suggestions
miss=$(curl -fsS --max-time 10 "$url/search?query=coronavirs")
[[ "$miss" == *"Did you mean"* ]]
[[ "$miss" == *">coronavirus</a>"* ]]
[[ "$miss" != *">coronavirs</a>"* ]]
[[ "$(curl -fsS --max-time 10 "$url/search?query=coronavirs&page=2")" != *"Did you mean"* ]]