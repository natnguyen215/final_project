CREATE index ON tweets_jsonb USING gin(
     (data->'entities'->'hashtags')
);

CREATE index ON tweets_jsonb USING gin(
    (data->'extended_tweet'->'entities'->'hashtags')
);

CREATE index ON tweets_jsonb USING gin(
    to_tsvector('english',
        COALESCE(data->'extended_tweet'->>'full_text', data->>'text')
    )
);

