SELECT tag, count(*) AS count
FROM (
    SELECT DISTINCT id_tweets, '#' || (jsonb->>'text') AS tag
    FROM (
        SELECT
            data->>'id' AS id_tweets,
            jsonb_array_elements(
                COALESCE(data->'entities'->'hashtags','[]') ||
                COALESCE(data->'extended_tweet'->'entities'->'hashtags','[]')
            ) AS jsonb
        FROM tweets_jsonb
        WHERE to_tsvector('english',
            COALESCE(data->'extended_tweet'->>'full_text', data->>'text')
        ) @@ to_tsquery('english', 'coronavirus')
        AND (data ->> 'lang') = 'en'
    ) t
    UNION ALL
    SELECT DISTINCT id_tweets, '$' || (jsonb->>'text') AS tag
    FROM (
        SELECT
            data->>'id' AS id_tweets,
            jsonb_array_elements(
                COALESCE(data->'entities'->'symbols','[]') ||
                COALESCE(data->'extended_tweet'->'entities'->'symbols','[]')
            ) AS jsonb
        FROM tweets_jsonb
        WHERE to_tsvector('english',
            COALESCE(data->'extended_tweet'->>'full_text', data->>'text')
        ) @@ to_tsquery('english', 'coronavirus')
        AND (data->>'lang') = 'en'
    ) t2
) t3
GROUP BY (tag)
ORDER BY count DESC, tag
LIMIT 1000;
