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
    RAISE EXCEPTION 'InvalidListenerException';
  END IF;
  IF range_days <= 0 THEN
    RAISE EXCEPTION 'InvalidDateRangeException';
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
