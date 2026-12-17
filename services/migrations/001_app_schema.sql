CREATE EXTENSION IF NOT EXISTS rum;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE TABLE IF NOT EXISTS credentials (
    id_users BIGINT PRIMARY KEY,
    username TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS search_terms (
    word TEXT PRIMARY KEY
);

CREATE INDEX IF NOT EXISTS search_terms_word_trgm_idx
    ON search_terms USING gin (word gin_trgm_ops);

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

/*
 * The /search spelling suggestions read from this vocabulary.  Building it
 * tokenizes every tweet, so it only happens when the tweets table is small
 * (the development fixtures).  The LIMIT keeps the check cheap on the large
 * twitter database, where the vocabulary is built once by hand with
 * production-manual.sql instead.
 */
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM search_terms)
       AND (SELECT count(*) FROM (SELECT 1 FROM tweets LIMIT 1001) AS small) < 1001
    THEN
        INSERT INTO search_terms (word)
        SELECT word FROM ts_stat('SELECT to_tsvector(''english'', text) FROM tweets')
        ON CONFLICT DO NOTHING;
    END IF;
END
$$;
