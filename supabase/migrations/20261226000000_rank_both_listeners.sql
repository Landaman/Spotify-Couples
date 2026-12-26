-- Each ranking now returns both listeners’ top five, so none of them takes a listener
DROP FUNCTION public.get_top_songs (public.top_listens_listener, integer);

DROP FUNCTION public.get_top_albums (public.top_listens_listener, integer);

DROP FUNCTION public.get_top_artists (public.top_listens_listener, integer);

DROP FUNCTION public.get_top_genres (public.top_listens_listener, integer);

DROP FUNCTION private.get_track_play_counts (public.top_listens_listener, integer);

DROP TYPE public.top_listens_listener;

CREATE FUNCTION private.get_track_play_counts (range_days integer) RETURNS TABLE (
  track_id text,
  user_plays bigint,
  partner_plays bigint
) LANGUAGE plpgsql
SET
  search_path = ''
  -- Let PostgreSQL plan all-time and date-filtered scans using the actual parameters
SET
  plan_cache_mode = force_custom_plan AS $$
DECLARE
  requesting_user_id uuid := auth.uid ();
  partner_id uuid := private.get_partner_id ();
  range_end timestamp with time zone := statement_timestamp();
  range_start timestamp with time zone;
BEGIN
  IF partner_id IS NULL THEN
    RAISE EXCEPTION 'NoPartnerException';
  END IF;

  IF range_days <= 0 THEN
    RAISE EXCEPTION 'InvalidDateRangeException' USING ERRCODE = 'invalid_parameter_value';
  END IF;

  range_start := date_subtract (range_end, make_interval(days => range_days),
    'UTC');
  RETURN QUERY
  SELECT
    played_track.track_id,
    count(*) FILTER (WHERE played_track.user_id = requesting_user_id) AS user_plays,
    count(*) FILTER (WHERE played_track.user_id = partner_id) AS partner_plays
  FROM
    public.plays AS played_track
  WHERE
    played_track.user_id IN (requesting_user_id, partner_id)
    AND (range_start IS NULL
      OR (played_track.played_date_time >= range_start
        AND played_track.played_date_time < range_end))
  GROUP BY
    played_track.track_id;
END;
$$;

REVOKE
EXECUTE ON FUNCTION private.get_track_play_counts (integer)
FROM
  public,
  anon,
  authenticated;

-- Each ranking returns both listeners’ top five, with a NULL rank outside a listener’s list
CREATE FUNCTION public.get_top_songs (range_days integer) RETURNS TABLE (
  track public.top_songs_track,
  user_plays bigint,
  partner_plays bigint,
  user_rank integer,
  partner_rank integer
) LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
BEGIN
  -- Select the winners before fetching track, album, and artist details
  RETURN QUERY WITH ranked AS (
    SELECT
      totals.*,
      CASE
        WHEN totals.user_plays > 0 THEN row_number() OVER (
          ORDER BY
            totals.user_plays DESC,
            totals.track_id
        )::integer
      END AS user_rank,
      CASE
        WHEN totals.partner_plays > 0 THEN row_number() OVER (
          ORDER BY
            totals.partner_plays DESC,
            totals.track_id
        )::integer
      END AS partner_rank
    FROM
      private.get_track_play_counts (range_days) AS totals
)
SELECT
  ROW (tracks.id,
    tracks.name,
    ROW (albums.id,
      albums.name,
      albums.picture_url)::public.top_songs_album,
    ARRAY (
      SELECT
        ROW (artists.id,
          artists.name)::public.top_songs_artist
      FROM
        unnest(tracks.artist_ids)
        WITH ORDINALITY AS track_artists (id,
        ORDINALITY)
        JOIN public.artists AS artists ON artists.id = track_artists.id
      ORDER BY
        track_artists.ordinality))::public.top_songs_track,
  ranked.user_plays,
  ranked.partner_plays,
  CASE WHEN ranked.user_rank <= 5 THEN ranked.user_rank END,
  CASE WHEN ranked.partner_rank <= 5 THEN ranked.partner_rank END
FROM
  ranked
    INNER JOIN public.tracks AS tracks ON tracks.id = ranked.track_id
    INNER JOIN public.albums AS albums ON albums.id = tracks.album_id
  WHERE
    ranked.user_rank <= 5
    OR ranked.partner_rank <= 5;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_top_songs (integer)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_top_songs (integer) TO authenticated;

CREATE FUNCTION public.get_top_albums (range_days integer) RETURNS TABLE (
  id text,
  name text,
  picture_url text,
  user_plays bigint,
  partner_plays bigint,
  user_rank integer,
  partner_rank integer
) LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
BEGIN
  RETURN QUERY WITH totals AS (
    SELECT
      track.album_id AS id,
      sum(counts.user_plays)::bigint AS user_plays,
      sum(counts.partner_plays)::bigint AS partner_plays
    FROM
      private.get_track_play_counts (range_days) AS counts
      JOIN public.tracks AS track ON track.id = counts.track_id
    GROUP BY
      track.album_id
), ranked AS (
    SELECT
      totals.*,
      CASE
        WHEN totals.user_plays > 0 THEN row_number() OVER (
          ORDER BY
            totals.user_plays DESC,
            totals.id
        )::integer
      END AS user_rank,
      CASE
        WHEN totals.partner_plays > 0 THEN row_number() OVER (
          ORDER BY
            totals.partner_plays DESC,
            totals.id
        )::integer
      END AS partner_rank
    FROM
      totals
)
SELECT
  album.id,
  album.name,
  album.picture_url,
  ranked.user_plays,
  ranked.partner_plays,
  CASE WHEN ranked.user_rank <= 5 THEN ranked.user_rank END,
  CASE WHEN ranked.partner_rank <= 5 THEN ranked.partner_rank END
FROM
  ranked
  JOIN public.albums AS album ON album.id = ranked.id
WHERE
  ranked.user_rank <= 5
  OR ranked.partner_rank <= 5;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_top_albums (integer)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_top_albums (integer) TO authenticated;

CREATE FUNCTION public.get_top_artists (range_days integer) RETURNS TABLE (
  id text,
  name text,
  picture_url text,
  user_plays bigint,
  partner_plays bigint,
  user_rank integer,
  partner_rank integer
) LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
BEGIN
  RETURN QUERY WITH totals AS (
    SELECT
      credit.id AS id,
      sum(counts.user_plays)::bigint AS user_plays,
      sum(counts.partner_plays)::bigint AS partner_plays
    FROM
      private.get_track_play_counts (range_days) AS counts
      JOIN public.tracks AS track ON track.id = counts.track_id
      JOIN public.artists AS credit ON credit.id = ANY (track.artist_ids)
    GROUP BY
      credit.id
), ranked AS (
    SELECT
      totals.*,
      CASE
        WHEN totals.user_plays > 0 THEN row_number() OVER (
          ORDER BY
            totals.user_plays DESC,
            totals.id
        )::integer
      END AS user_rank,
      CASE
        WHEN totals.partner_plays > 0 THEN row_number() OVER (
          ORDER BY
            totals.partner_plays DESC,
            totals.id
        )::integer
      END AS partner_rank
    FROM
      totals
)
SELECT
  artist.id,
  artist.name,
  artist.picture_url,
  ranked.user_plays,
  ranked.partner_plays,
  CASE WHEN ranked.user_rank <= 5 THEN ranked.user_rank END,
  CASE WHEN ranked.partner_rank <= 5 THEN ranked.partner_rank END
FROM
  ranked
  JOIN public.artists AS artist ON artist.id = ranked.id
WHERE
  ranked.user_rank <= 5
  OR ranked.partner_rank <= 5;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_top_artists (integer)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_top_artists (integer) TO authenticated;

CREATE FUNCTION public.get_top_genres (range_days integer) RETURNS TABLE (
  name text,
  user_plays bigint,
  partner_plays bigint,
  user_rank integer,
  partner_rank integer
) LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
BEGIN
  RETURN QUERY WITH totals AS (
    SELECT
      credit.name AS id,
      sum(counts.user_plays)::bigint AS user_plays,
      sum(counts.partner_plays)::bigint AS partner_plays
    FROM
      private.get_track_play_counts (range_days) AS counts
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
), ranked AS (
    SELECT
      totals.*,
      CASE
        WHEN totals.user_plays > 0 THEN row_number() OVER (
          ORDER BY
            totals.user_plays DESC,
            totals.id
        )::integer
      END AS user_rank,
      CASE
        WHEN totals.partner_plays > 0 THEN row_number() OVER (
          ORDER BY
            totals.partner_plays DESC,
            totals.id
        )::integer
      END AS partner_rank
    FROM
      totals
)
  SELECT
    ranked.id,
    ranked.user_plays,
    ranked.partner_plays,
    CASE WHEN ranked.user_rank <= 5 THEN ranked.user_rank END,
    CASE WHEN ranked.partner_rank <= 5 THEN ranked.partner_rank END
  FROM
    ranked
  WHERE
    ranked.user_rank <= 5
    OR ranked.partner_rank <= 5;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_top_genres (integer)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_top_genres (integer) TO authenticated;
