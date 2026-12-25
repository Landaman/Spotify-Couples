-- PostgreSQL requires dropping the functions to remove argument defaults
DROP FUNCTION public.get_top_artists (public.top_listens_listener, integer);

DROP FUNCTION public.get_top_genres (public.top_listens_listener, integer);

DROP FUNCTION public.set_listener_time_zone (text);

CREATE FUNCTION public.get_top_artists (
  listener public.top_listens_listener,
  range_days integer
) RETURNS TABLE (
  id text,
  name text,
  picture_url text,
  plays bigint,
  user_plays bigint,
  partner_plays bigint
) LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
BEGIN
  RETURN QUERY WITH ranked AS (
    SELECT
      credit.id AS id,
      sum(counts.plays)::bigint AS plays,
      sum(counts.user_plays)::bigint AS user_plays,
      sum(counts.partner_plays)::bigint AS partner_plays
    FROM
      private.get_track_play_counts (listener, range_days) AS counts
      JOIN public.tracks AS track ON track.id = counts.track_id
      JOIN public.artists AS credit ON credit.id = ANY (track.artist_ids)
    GROUP BY
      credit.id
    HAVING
      sum(counts.plays) > 0
    ORDER BY
      plays DESC,
      credit.id
    LIMIT 5
)
SELECT
  artist.id,
  artist.name,
  artist.picture_url,
  ranked.plays,
  ranked.user_plays,
  ranked.partner_plays
FROM
  ranked
  JOIN public.artists AS artist ON artist.id = ranked.id
ORDER BY
  ranked.plays DESC,
  ranked.id;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_top_artists (public.top_listens_listener, integer)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_top_artists (public.top_listens_listener, integer) TO authenticated;

CREATE FUNCTION public.get_top_genres (
  listener public.top_listens_listener,
  range_days integer
) RETURNS TABLE (
  name text,
  plays bigint,
  user_plays bigint,
  partner_plays bigint
) LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
BEGIN
  RETURN QUERY WITH ranked AS (
    SELECT
      credit.name AS id,
      sum(counts.plays)::bigint AS plays,
      sum(counts.user_plays)::bigint AS user_plays,
      sum(counts.partner_plays)::bigint AS partner_plays
    FROM
      private.get_track_play_counts (listener, range_days) AS counts
      JOIN public.tracks AS track ON track.id = counts.track_id
      CROSS JOIN LATERAL (
        -- A play counts once per genre even when it comes from multiple credited artists
        SELECT DISTINCT
          genre.name
        FROM
          public.artists AS artist
          CROSS JOIN LATERAL unnest(artist.genres) AS genre (name)
        WHERE
          artist.id = ANY (track.artist_ids)
          AND btrim(genre.name) <> '') AS credit
      GROUP BY
        credit.name
      HAVING
        sum(counts.plays) > 0
      ORDER BY
        plays DESC,
        credit.name
      LIMIT 5
)
  SELECT
    ranked.id,
    ranked.plays,
    ranked.user_plays,
    ranked.partner_plays
  FROM
    ranked
  ORDER BY
    ranked.plays DESC,
    ranked.id;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_top_genres (public.top_listens_listener, integer)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_top_genres (public.top_listens_listener, integer) TO authenticated;

-- Sets the authenticated listener's time zone. NULL clears the setting.
CREATE FUNCTION public.set_listener_time_zone (listener_time_zone text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
BEGIN
  IF listener_time_zone IS NOT NULL AND NOT EXISTS (
    SELECT
      1
    FROM
      private.supported_listening_time_zones
    WHERE
      name = listener_time_zone) THEN
    RAISE EXCEPTION 'InvalidTimeZoneException'
      USING ERRCODE = '22023', DETAIL = 'The submitted time zone is not a supported IANA identifier';
  END IF;

  INSERT INTO public.listener_settings (listener_id, time_zone)
    VALUES (auth.uid (), listener_time_zone)
  ON CONFLICT (listener_id)
    DO UPDATE SET
      time_zone = EXCLUDED.time_zone;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.set_listener_time_zone (text)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.set_listener_time_zone (text) TO authenticated;
