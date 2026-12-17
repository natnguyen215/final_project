-- Idempotent application schema. Safe to run on an already initialized
-- database; it only creates missing objects and never builds an index
-- that would be expensive on a large dataset.

CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS rum;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE TABLE IF NOT EXISTS users (
    id_users BIGINT,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,
    urls TEXT,
    friends_count INTEGER,
    listed_count INTEGER,
    favourites_count INTEGER,
    statuses_count INTEGER,
    protected BOOLEAN,
    verified BOOLEAN,
    screen_name TEXT,
    name TEXT,
    location TEXT,
    description TEXT,
    withheld_in_countries VARCHAR(2)[]
);

CREATE TABLE IF NOT EXISTS tweets (
    id_tweets BIGINT,
    id_users BIGINT,
    created_at TIMESTAMPTZ,
    in_reply_to_status_id BIGINT,
    in_reply_to_user_id BIGINT,
    quoted_status_id BIGINT,
    retweet_count SMALLINT,
    favorite_count SMALLINT,
    quote_count SMALLINT,
    withheld_copyright BOOLEAN,
    withheld_in_countries VARCHAR(2)[],
    source TEXT,
    text TEXT,
    country_code VARCHAR(2),
    state_code VARCHAR(2),
    lang TEXT,
    place_name TEXT,
    geo geometry
);

CREATE TABLE IF NOT EXISTS credentials (
    id_users BIGINT PRIMARY KEY,
    username TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL
);



CREATE SEQUENCE IF NOT EXISTS tweets_id_tweets_seq;

SELECT setval(
    'users_id_users_seq',
    COALESCE((SELECT MAX(id_users) FROM users), 0) + 1,
    false
);

SELECT setval(
    'tweets_id_tweets_seq',
    COALESCE((SELECT MAX(id_tweets) FROM tweets), 0) + 1,
    false
);
