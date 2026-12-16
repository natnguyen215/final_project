select tag, count(*) as count from
(SELECT DISTINCT id_tweets, '#' || (jsonb->>'text'::TEXT) AS tag
    FROM (
        SELECT
            data->>'id' AS id_tweets,
            jsonb_array_elements(
                COALESCE(data->'entities'->'hashtags','[]') ||
                COALESCE(data->'extended_tweet'->'entities'->'hashtags','[]')
            ) AS jsonb
        FROM tweets_jsonb
WHERE  (data -> 'entities' -> 'hashtags') @> '[{"text": "coronavirus"}]'
 OR (data -> 'extended_tweet' -> 'entities' -> 'hashtags') @> '[{"text": "coronavirus"}]'
    ) t
) t2 
GROUP BY (1)
ORDER BY count DESC,tag
LIMIT 1000;
