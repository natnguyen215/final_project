CREATE INDEX ON tweet_tags(tag) include (id_tweets);
CREATE INDEX ON tweet_tags(id_tweets) include (tag); 
CREATE INDEX ON tweets(id_tweets) include (lang); 
CREATE INDEX ON tweets USING gin(to_tsvector('english', text));
