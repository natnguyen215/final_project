CREATE EXTENSION IF NOT EXISTS rum;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- Verify that the normalized Twitter schema already exists.
SELECT id_users, screen_name, name FROM users LIMIT 0;
SELECT id_tweets, id_users, created_at, text FROM tweets LIMIT 0;

CREATE TABLE IF NOT EXISTS credentials (
    id_users BIGINT PRIMARY KEY,
    username TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL
);

DO $$
BEGIN
    IF to_regclass('public.users_id_users_seq') IS NULL THEN
        CREATE SEQUENCE public.users_id_users_seq;
        PERFORM setval(
            'public.users_id_users_seq',
            GREATEST(COALESCE((SELECT MAX(id_users) FROM users), 0) + 1, 1),
            false
        );
    END IF;

    IF to_regclass('public.tweets_id_tweets_seq') IS NULL THEN
        CREATE SEQUENCE public.tweets_id_tweets_seq;
        PERFORM setval(
            'public.tweets_id_tweets_seq',
            GREATEST(COALESCE((SELECT MAX(id_tweets) FROM tweets), 0) + 1, 1),
            false
        );
    END IF;
END
$$;
