CREATE TABLE IF NOT EXISTS credentials (
    id_users BIGINT PRIMARY KEY,
    username TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL
);

CREATE SEQUENCE IF NOT EXISTS users_id_users_seq;

CREATE SEQUENCE IF NOT EXISTS tweets_id_tweets_seq;

ALTER TABLE users ADD CONSTRAINT users_pkey PRIMARY KEY (id_users);

ALTER TABLE tweets ADD CONSTRAINT tweets_pkey PRIMARY KEY (id_tweets);

CREATE INDEX IF NOT EXISTS tweets_created_at_idx
    ON tweets (created_at DESC);

CREATE INDEX IF NOT EXISTS tweets_text_rum_idx
    ON tweets USING rum (to_tsvector('english', text) rum_tsvector_ops);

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
