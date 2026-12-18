INSERT INTO users (id_users, created_at, screen_name, name)
VALUES
    (1, now() - interval '3 hours', 'alice', 'Alice'),
    (2, now() - interval '2 hours', 'bob', 'Bob'),
    (3, now() - interval '1 hour', 'carol', 'Carol');

INSERT INTO tweets (id_tweets, id_users, created_at, text, lang)
VALUES
    (101, 1, now() - interval '3 hours',
     'hello world from alice', 'en'),
    (102, 2, now() - interval '2 hours',
     'hello there, this is bob', 'en'),
    (103, 3, now() - interval '1 hour',
     'coronavirus update from carol', 'en');

SELECT setval(
    'users_id_users_seq',
    (SELECT MAX(id_users) FROM users) + 1,
    false
);

SELECT setval(
    'tweets_id_tweets_seq',
    (SELECT MAX(id_tweets) FROM tweets) + 1,
    false
);

-- Words for the /search spelling suggestions, kept as written ("simple")
-- so that suggestions are real words instead of stemmed lexemes.
INSERT INTO search_terms (word)
SELECT word FROM ts_stat($$SELECT to_tsvector('simple', text) FROM tweets$$)
ON CONFLICT DO NOTHING;
