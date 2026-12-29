CREATE TYPE public.top_songs_artist AS (id text, name text);

CREATE TYPE public.top_songs_album AS (id text, name text, picture_url text);

CREATE TYPE public.top_songs_track AS (
  id text,
  name text,
  album public.top_songs_album,
  artists public.top_songs_artist[]
);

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
    RAISE EXCEPTION 'InvalidDateRangeException'
      USING ERRCODE = 'invalid_parameter_value';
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
      CASE WHEN totals.user_plays > 0 THEN
        row_number() OVER (ORDER BY totals.user_plays DESC,
          totals.track_id)::integer
      END AS user_rank,
      CASE WHEN totals.partner_plays > 0 THEN
        row_number() OVER (ORDER BY totals.partner_plays DESC,
          totals.track_id)::integer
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
  CASE WHEN ranked.user_rank <= 5 THEN
    ranked.user_rank
  END,
  CASE WHEN ranked.partner_rank <= 5 THEN
    ranked.partner_rank
  END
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
),
ranked AS (
  SELECT
    totals.*,
    CASE WHEN totals.user_plays > 0 THEN
      row_number() OVER (ORDER BY totals.user_plays DESC,
        totals.id)::integer
    END AS user_rank,
    CASE WHEN totals.partner_plays > 0 THEN
      row_number() OVER (ORDER BY totals.partner_plays DESC,
        totals.id)::integer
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
  CASE WHEN ranked.user_rank <= 5 THEN
    ranked.user_rank
  END,
  CASE WHEN ranked.partner_rank <= 5 THEN
    ranked.partner_rank
  END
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
),
ranked AS (
  SELECT
    totals.*,
    CASE WHEN totals.user_plays > 0 THEN
      row_number() OVER (ORDER BY totals.user_plays DESC,
        totals.id)::integer
    END AS user_rank,
    CASE WHEN totals.partner_plays > 0 THEN
      row_number() OVER (ORDER BY totals.partner_plays DESC,
        totals.id)::integer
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
  CASE WHEN ranked.user_rank <= 5 THEN
    ranked.user_rank
  END,
  CASE WHEN ranked.partner_rank <= 5 THEN
    ranked.partner_rank
  END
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
),
ranked AS (
  SELECT
    totals.*,
    CASE WHEN totals.user_plays > 0 THEN
      row_number() OVER (ORDER BY totals.user_plays DESC,
        totals.id)::integer
    END AS user_rank,
    CASE WHEN totals.partner_plays > 0 THEN
      row_number() OVER (ORDER BY totals.partner_plays DESC,
        totals.id)::integer
    END AS partner_rank
  FROM
    totals
)
SELECT
  ranked.id,
  ranked.user_plays,
  ranked.partner_plays,
  CASE WHEN ranked.user_rank <= 5 THEN
    ranked.user_rank
  END,
  CASE WHEN ranked.partner_rank <= 5 THEN
    ranked.partner_rank
  END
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

CREATE TYPE public.listening_time_bucket AS enum('day', 'month', 'year');

CREATE TYPE public.listening_time_point AS (
  bucket date,
  user_duration_ms bigint,
  partner_duration_ms bigint
);

-- Estimate listening time from full track durations for recorded plays
CREATE FUNCTION public.get_listening_time (range_days integer, viewer_time_zone text) RETURNS TABLE (
  resolved_bucket_size public.listening_time_bucket,
  user_total_duration_ms bigint,
  partner_total_duration_ms bigint,
  buckets public.listening_time_point[]
) LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = ''
SET
  plan_cache_mode = force_custom_plan AS $$
DECLARE
  requesting_user_id uuid := auth.uid ();
  partner_id uuid := private.get_partner_id ();
  range_end timestamptz := statement_timestamp();
  range_start timestamptz;
  max_buckets CONSTANT integer := 120;
  bucket_range_start timestamptz;
  effective_bucket_size public.listening_time_bucket;
  first_bucket timestamp;
  last_bucket timestamp;
  bucket_step interval;
BEGIN
  IF partner_id IS NULL THEN
    RAISE EXCEPTION 'NoPartnerException';
  END IF;
  IF range_days <= 0 THEN
    RAISE EXCEPTION 'InvalidDateRangeException'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  IF viewer_time_zone IS NULL OR NOT EXISTS (
    SELECT
      1
    FROM
      pg_catalog.pg_timezone_names AS zones
    WHERE
      zones.name = viewer_time_zone) THEN
    RAISE EXCEPTION 'InvalidViewerTimeZoneException'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;
  -- Reject spans longer than any supported bucket size before date arithmetic
  IF range_days > max_buckets * 366 THEN
    RAISE EXCEPTION 'ListeningTimeBucketLimitExceeded'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  IF range_days IS NULL THEN
    SELECT
      min(plays.played_date_time)
    INTO
      bucket_range_start
    FROM
      public.plays AS plays
    WHERE
      plays.user_id IN (requesting_user_id, partner_id)
      AND plays.played_date_time < range_end;
    IF bucket_range_start IS NULL THEN
      RETURN QUERY
      SELECT
        'month'::public.listening_time_bucket,
        0::bigint,
        0::bigint,
        ARRAY[]::public.listening_time_point[];
      RETURN;
    END IF;
  ELSE
    range_start := date_subtract (range_end, make_interval(days => range_days),
      'UTC');
    bucket_range_start := range_start;
  END IF;
  -- Use the viewer's calendar for both listeners, keeping the UTC rolling range
  -- Start with daily buckets for fixed ranges and monthly buckets for all time
  FOREACH effective_bucket_size IN ARRAY enum_range((
    CASE WHEN range_days IS NULL THEN
      'month'
    ELSE
      'day'
    END)::public.listening_time_bucket, NULL::public.listening_time_bucket)
  LOOP
    first_bucket := date_trunc(effective_bucket_size::text, bucket_range_start
      AT TIME ZONE viewer_time_zone);
    last_bucket := date_trunc(effective_bucket_size::text, range_end AT TIME
      ZONE viewer_time_zone);
    bucket_step := ('1 ' || effective_bucket_size::text)::interval;
    EXIT
    WHEN first_bucket + max_buckets * bucket_step > last_bucket;
  END LOOP;
  -- The series includes both endpoints, so 120 intervals would emit 121 rows
  IF first_bucket + max_buckets * bucket_step <= last_bucket THEN
    IF range_days IS NOT NULL THEN
      RAISE EXCEPTION 'ListeningTimeBucketLimitExceeded'
        USING ERRCODE = 'invalid_parameter_value';
    END IF;
    -- An all-time range can exceed the limit because of stored play history
    RAISE EXCEPTION 'ListeningTimeBucketLimitExceeded'
      USING ERRCODE = 'P0120';
  END IF;

  RETURN QUERY WITH durations AS (
    SELECT
      date_trunc(effective_bucket_size::text, plays.played_date_time AT TIME
	ZONE viewer_time_zone) AS bucket_start,
      sum(tracks.duration_ms) FILTER (WHERE plays.user_id = requesting_user_id) AS user_ms,
      sum(tracks.duration_ms) FILTER (WHERE plays.user_id = partner_id) AS partner_ms
    FROM
      public.plays AS plays
      JOIN public.tracks AS tracks ON tracks.id = plays.track_id
    WHERE
      plays.user_id IN (requesting_user_id, partner_id)
      AND plays.played_date_time < range_end
      AND (range_start IS NULL
        OR plays.played_date_time >= range_start)
    GROUP BY
      bucket_start
)
  SELECT
    effective_bucket_size,
    coalesce(sum(durations.user_ms), 0)::bigint,
    coalesce(sum(durations.partner_ms), 0)::bigint,
    array_agg(ROW (series.bucket_start::date, coalesce(durations.user_ms, 0),
      coalesce(durations.partner_ms, 0))::public.listening_time_point ORDER BY
      series.bucket_start)
  FROM
    generate_series(first_bucket, last_bucket, bucket_step) AS series (bucket_start)
  LEFT JOIN durations USING (bucket_start);
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_listening_time (integer, text)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_listening_time (integer, text) TO authenticated;

-- Estimate each listener's average day using their saved time zone
CREATE FUNCTION public.get_average_listening_day (
  range_days integer
) RETURNS TABLE (
  hour_of_day integer,
  user_average_ms double precision,
  partner_average_ms double precision
) LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = ''
SET
  plan_cache_mode = force_custom_plan AS $$
DECLARE
  requesting_user_id uuid := auth.uid ();
  partner_id uuid := private.get_partner_id ();
  range_end timestamptz := statement_timestamp();
  range_start timestamptz;
BEGIN
  IF partner_id IS NULL THEN
    RAISE EXCEPTION 'NoPartnerException';
  END IF;
  IF range_days <= 0 THEN
    RAISE EXCEPTION 'InvalidDateRangeException' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  range_start := date_subtract(range_end, make_interval(days => range_days), 'UTC');

  RETURN QUERY WITH listeners AS (
    SELECT
      listener.id,
      settings.time_zone,
      -- Use full history even when the listener has no plays in the selected window
      (
        SELECT history.played_date_time
        FROM public.plays AS history
        WHERE history.user_id = listener.id AND history.played_date_time < range_end
        ORDER BY history.played_date_time
        LIMIT 1
      ) AS first_play
    FROM
      (VALUES (requesting_user_id), (partner_id)) AS listener (id)
      JOIN public.listener_settings AS settings ON settings.listener_id = listener.id
    WHERE
      settings.time_zone IS NOT NULL
  ), hourly AS (
    SELECT
      listeners.id,
      extract(hour FROM plays.played_date_time AT TIME ZONE listeners.time_zone)::integer AS hour,
      sum(tracks.duration_ms) AS duration_ms
    FROM
      listeners
      JOIN public.plays AS plays ON plays.user_id = listeners.id
      JOIN public.tracks AS tracks ON tracks.id = plays.track_id
    WHERE
      plays.played_date_time < range_end
      AND (range_start IS NULL OR plays.played_date_time >= range_start)
    GROUP BY
      listeners.id, hour
  ), averages AS (
    SELECT
      hours.hour,
      listeners.id,
      -- Count inactive local days since the first play, bounded by any selected range
      coalesce(hourly.duration_ms, 0)::double precision / coalesce(
        least(
          range_days,
          (range_end AT TIME ZONE listeners.time_zone)::date -
          (listeners.first_play AT TIME ZONE listeners.time_zone)::date + 1
        ),
        1
      ) AS average_ms
    FROM
      generate_series(0, 23) AS hours (hour)
      CROSS JOIN listeners
      LEFT JOIN hourly ON hourly.id = listeners.id AND hourly.hour = hours.hour
  )
  SELECT
    hours.hour,
    max(averages.average_ms) FILTER (WHERE averages.id = requesting_user_id),
    max(averages.average_ms) FILTER (WHERE averages.id = partner_id)
  FROM
    generate_series(0, 23) AS hours (hour)
    LEFT JOIN averages ON averages.hour = hours.hour
  GROUP BY
    hours.hour
  ORDER BY
    hours.hour;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_average_listening_day (integer)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_average_listening_day (integer) TO authenticated;
