--
-- PostgreSQL database dump
--

\restrict qZXbnszOiHwDwZKlDmTCvtzIl3EQZ4RRk9KjbcfaaVTgon4yDHOGCCHSvh3cTo5

-- Dumped from database version 17.12 (Debian 17.12-1.pgdg13+1)
-- Dumped by pg_dump version 17.12 (Debian 17.12-1.pgdg13+1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: topology; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA topology;


--
-- Name: SCHEMA topology; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA topology IS 'PostGIS Topology schema';


--
-- Name: postgis; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis WITH SCHEMA public;


--
-- Name: EXTENSION postgis; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION postgis IS 'PostGIS geometry and geography spatial types and functions';


--
-- Name: postgis_topology; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis_topology WITH SCHEMA topology;


--
-- Name: EXTENSION postgis_topology; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION postgis_topology IS 'PostGIS topology spatial types and functions';


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: tweet_media; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tweet_media (
    id_tweets bigint,
    urls text,
    type text
);


--
-- Name: tweet_mentions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tweet_mentions (
    id_tweets bigint,
    id_users bigint
);


--
-- Name: tweet_tags; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tweet_tags (
    id_tweets bigint,
    tag text
);


--
-- Name: TABLE tweet_tags; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.tweet_tags IS 'This table links both hashtags and cashtags';


--
-- Name: tweet_tags_cooccurrence; Type: MATERIALIZED VIEW; Schema: public; Owner: -
--

CREATE MATERIALIZED VIEW public.tweet_tags_cooccurrence AS
 SELECT t1.tag AS tag1,
    t2.tag AS tag2,
    count(*) AS total
   FROM (public.tweet_tags t1
     JOIN public.tweet_tags t2 ON ((t1.id_tweets = t2.id_tweets)))
  GROUP BY t1.tag, t2.tag
  ORDER BY (count(*)) DESC
  WITH NO DATA;


--
-- Name: tweet_tags_total; Type: MATERIALIZED VIEW; Schema: public; Owner: -
--

CREATE MATERIALIZED VIEW public.tweet_tags_total AS
 SELECT row_number() OVER (ORDER BY (count(*)) DESC) AS "row",
    tag,
    count(*) AS total
   FROM public.tweet_tags
  GROUP BY tag
  ORDER BY (count(*)) DESC
  WITH NO DATA;


--
-- Name: tweet_urls; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tweet_urls (
    id_tweets bigint,
    urls text
);


--
-- Name: tweets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tweets (
    id_tweets bigint,
    id_users bigint,
    created_at timestamp with time zone,
    in_reply_to_status_id bigint,
    in_reply_to_user_id bigint,
    quoted_status_id bigint,
    retweet_count smallint,
    favorite_count smallint,
    quote_count smallint,
    withheld_copyright boolean,
    withheld_in_countries character varying(2)[],
    source text,
    text text,
    country_code character varying(2),
    state_code character varying(2),
    lang text,
    place_name text,
    geo public.geometry
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id_users bigint,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    urls text,
    friends_count integer,
    listed_count integer,
    favourites_count integer,
    statuses_count integer,
    protected boolean,
    verified boolean,
    screen_name text,
    name text,
    location text,
    description text,
    withheld_in_countries character varying(2)[]
);


--
-- Name: tweet_tags_id_tweets_tag_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX tweet_tags_id_tweets_tag_idx ON public.tweet_tags USING btree (id_tweets) INCLUDE (tag);


--
-- Name: tweet_tags_tag_id_tweets_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX tweet_tags_tag_id_tweets_idx ON public.tweet_tags USING btree (tag) INCLUDE (id_tweets);


--
-- Name: tweets_id_tweets_lang_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX tweets_id_tweets_lang_idx ON public.tweets USING btree (id_tweets) INCLUDE (lang);


--
-- Name: tweets_to_tsvector_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX tweets_to_tsvector_idx ON public.tweets USING gin (to_tsvector('english'::regconfig, text));


--
-- PostgreSQL database dump complete
--

\unrestrict qZXbnszOiHwDwZKlDmTCvtzIl3EQZ4RRk9KjbcfaaVTgon4yDHOGCCHSvh3cTo5

