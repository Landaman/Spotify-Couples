CREATE OR REPLACE FUNCTION private.get_track_play_counts (
  listener public.top_listens_listener,
  range_days integer
) RETURNS TABLE (
  track_id text,
  plays bigint,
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

  IF listener IS NULL THEN
    RAISE EXCEPTION 'InvalidListenerException' USING ERRCODE = 'null_value_not_allowed';
  END IF;
  IF range_days <= 0 THEN
    RAISE EXCEPTION 'InvalidDateRangeException' USING ERRCODE = 'invalid_parameter_value';
  END IF;

  range_start := date_subtract (range_end, make_interval(days => range_days),
    'UTC');
  -- Keep both listeners’ counts even when only one listener determines the ranking
  RETURN QUERY
  SELECT
    played_track.track_id,
    count(*) FILTER (WHERE CASE listener
      WHEN 'you' THEN
        played_track.user_id = requesting_user_id
      WHEN 'partner' THEN
        played_track.user_id = partner_id
      ELSE
        TRUE
      END) plays,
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

CREATE OR REPLACE FUNCTION public.get_listening_time (
  range_days integer,
  viewer_time_zone text
) RETURNS TABLE (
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
    RAISE EXCEPTION 'InvalidDateRangeException' USING ERRCODE = 'invalid_parameter_value';
  END IF;

  IF viewer_time_zone IS NULL OR NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_timezone_names AS zones WHERE zones.name = viewer_time_zone
  ) THEN
    RAISE EXCEPTION 'InvalidViewerTimeZoneException' USING ERRCODE = 'invalid_parameter_value';
  END IF;

  -- Reject spans longer than any supported bucket size before date arithmetic
  IF range_days > max_buckets * 366 THEN
    RAISE EXCEPTION 'ListeningTimeBucketLimitExceeded' USING ERRCODE = 'invalid_parameter_value';
  END IF;

  IF range_days IS NULL THEN
    SELECT
      min(plays.played_date_time) INTO bucket_range_start
    FROM
      public.plays AS plays
    WHERE
      plays.user_id IN (requesting_user_id, partner_id)
      AND plays.played_date_time < range_end;
    IF bucket_range_start IS NULL THEN
      RETURN QUERY SELECT
        'month'::public.listening_time_bucket, 0::bigint, 0::bigint, ARRAY[]::public.listening_time_point[];
      RETURN;
    END IF;
  ELSE
    range_start := date_subtract (range_end, make_interval(days => range_days), 'UTC');
    bucket_range_start := range_start;
  END IF;

  -- Use the viewer's calendar for both listeners, keeping the UTC rolling range
  -- Start with daily buckets for fixed ranges and monthly buckets for all time
  FOREACH effective_bucket_size IN ARRAY enum_range(
    (CASE WHEN range_days IS NULL THEN 'month' ELSE 'day' END)::public.listening_time_bucket,
    NULL::public.listening_time_bucket
  ) LOOP
    first_bucket := date_trunc(effective_bucket_size::text, bucket_range_start AT TIME ZONE viewer_time_zone);
    last_bucket := date_trunc(effective_bucket_size::text, range_end AT TIME ZONE viewer_time_zone);
    bucket_step := ('1 ' || effective_bucket_size::text)::interval;
    EXIT WHEN first_bucket + max_buckets * bucket_step > last_bucket;
  END LOOP;

  -- The series includes both endpoints, so 120 intervals would emit 121 rows
  IF first_bucket + max_buckets * bucket_step <= last_bucket THEN
    IF range_days IS NOT NULL THEN
      RAISE EXCEPTION 'ListeningTimeBucketLimitExceeded' USING ERRCODE = 'invalid_parameter_value';
    END IF;
    -- An all-time range can exceed the limit because of stored play history
    RAISE EXCEPTION 'ListeningTimeBucketLimitExceeded' USING ERRCODE = 'P0120';
  END IF;

  RETURN QUERY WITH durations AS (
    SELECT
      date_trunc(effective_bucket_size::text, plays.played_date_time AT TIME ZONE viewer_time_zone) AS bucket_start,
      sum(tracks.duration_ms) FILTER (WHERE plays.user_id = requesting_user_id) AS user_ms,
      sum(tracks.duration_ms) FILTER (WHERE plays.user_id = partner_id) AS partner_ms
    FROM
      public.plays AS plays
      JOIN public.tracks AS tracks ON tracks.id = plays.track_id
    WHERE
      plays.user_id IN (requesting_user_id, partner_id)
      AND plays.played_date_time < range_end
      AND (range_start IS NULL OR plays.played_date_time >= range_start)
    GROUP BY
      bucket_start
  )
  SELECT
    effective_bucket_size,
    coalesce(sum(durations.user_ms), 0)::bigint,
    coalesce(sum(durations.partner_ms), 0)::bigint,
    array_agg(
      ROW (series.bucket_start::date,
        coalesce(durations.user_ms, 0),
        coalesce(durations.partner_ms, 0))::public.listening_time_point
      ORDER BY series.bucket_start)
  FROM
    generate_series(first_bucket, last_bucket, bucket_step) AS series (bucket_start)
    LEFT JOIN durations USING (bucket_start);
END;
$$;
