CREATE TYPE public.listening_time_bucket AS enum('day', 'month', 'year');

-- Estimate listening time from full track durations for recorded plays
CREATE FUNCTION public.get_listening_time (
  range_days integer
) RETURNS TABLE (
  bucket date,
  user_duration_ms bigint,
  partner_duration_ms bigint,
  resolved_bucket_size public.listening_time_bucket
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
    RAISE EXCEPTION 'InvalidDateRangeException';
  END IF;

  -- Reject spans longer than any supported bucket size before date arithmetic
  IF range_days > max_buckets * 366 THEN
    RAISE EXCEPTION 'ListeningTimeBucketLimitExceeded' USING ERRCODE = 'P0120';
  END IF;

  IF range_days IS NULL THEN
    SELECT
      min(p.played_date_time) INTO bucket_range_start
    FROM
      public.plays AS p
    WHERE
      p.user_id IN (requesting_user_id, partner_id)
      AND p.played_date_time < range_end;
    IF bucket_range_start IS NULL THEN
      RETURN;
    END IF;
  ELSE
    range_start := date_subtract (range_end, make_interval(days => range_days), 'UTC');
    bucket_range_start := range_start;
  END IF;

  -- Start with daily buckets for fixed ranges and monthly buckets for all time
  FOREACH effective_bucket_size IN ARRAY enum_range(
    (CASE WHEN range_days IS NULL THEN 'month' ELSE 'day' END)::public.listening_time_bucket,
    NULL::public.listening_time_bucket
  ) LOOP
    first_bucket := date_trunc(effective_bucket_size::text, bucket_range_start AT TIME ZONE 'UTC');
    last_bucket := date_trunc(effective_bucket_size::text, range_end AT TIME ZONE 'UTC');
    bucket_step := ('1 ' || effective_bucket_size::text)::interval;
    EXIT WHEN first_bucket + max_buckets * bucket_step > last_bucket;
  END LOOP;

  -- The series includes both endpoints, so 120 intervals would emit 121 rows
  IF first_bucket + max_buckets * bucket_step <= last_bucket THEN
    RAISE EXCEPTION 'ListeningTimeBucketLimitExceeded' USING ERRCODE = 'P0120';
  END IF;

  RETURN QUERY WITH durations AS (
    SELECT
      date_trunc(effective_bucket_size::text, p.played_date_time AT TIME ZONE 'UTC') AS bucket_start,
      sum(t.duration_ms) FILTER (WHERE p.user_id = requesting_user_id) AS user_ms,
      sum(t.duration_ms) FILTER (WHERE p.user_id = partner_id) AS partner_ms
    FROM
      public.plays AS p
      JOIN public.tracks AS t ON t.id = p.track_id
    WHERE
      p.user_id IN (requesting_user_id, partner_id)
      AND p.played_date_time < range_end
      AND (range_start IS NULL OR p.played_date_time >= range_start)
    GROUP BY
      1
  )
  SELECT
    series.bucket_start::date,
    coalesce(durations.user_ms, 0),
    coalesce(durations.partner_ms, 0),
    effective_bucket_size
  FROM
    generate_series(first_bucket, last_bucket, bucket_step) AS series (bucket_start)
    LEFT JOIN durations USING (bucket_start)
  ORDER BY
    series.bucket_start;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_listening_time (integer)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_listening_time (integer) TO authenticated;
