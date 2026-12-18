--
-- Manual migration for the existing large twitter database.
--
-- Apply once, by hand, to a database that already contains the base twitter
-- schema (users, tweets, tweet_tags, ...):
--
--     psql "$DATABASE_URL" -v ON_ERROR_STOP=1 \
--         -f services/migrations/production-manual.sql
--
-- Everything here is additive: nothing is dropped, truncated or rewritten.
-- CREATE INDEX CONCURRENTLY cannot run inside a transaction block, so this
-- file must not be wrapped in BEGIN/COMMIT (psql -f is fine).
--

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

CREATE INDEX CONCURRENTLY IF NOT EXISTS users_id_users_idx
    ON users (id_users);

/*
 * The accounts created by the web application need user/tweet ids that do
 * not collide with the ids already in the large database, so the sequences
 * are seeded from the current maximums.  The MAX() scans happen once, only
 * when the sequence is created.
 */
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

-- Indexes used by the routes.  Expensive; see DEPLOY.md for timings.
CREATE INDEX CONCURRENTLY IF NOT EXISTS tweets_created_at_idx
    ON tweets (created_at DESC, id_tweets DESC);
CREATE INDEX CONCURRENTLY IF NOT EXISTS tweets_text_rum_idx
    ON tweets USING rum (to_tsvector('english', text) rum_tsvector_ops);
CREATE INDEX CONCURRENTLY IF NOT EXISTS search_terms_word_trgm_idx
    ON search_terms USING gin (word gin_trgm_ops);

-- Spelling vocabulary for /search.  Reads every tweet once; re-run it when
-- the tweets table grows a lot.  It is deliberately never run at startup.
INSERT INTO search_terms (word)
SELECT word FROM ts_stat($$SELECT to_tsvector('english', text) FROM tweets$$)
ON CONFLICT DO NOTHING;
