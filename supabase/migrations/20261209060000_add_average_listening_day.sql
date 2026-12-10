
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
    RAISE EXCEPTION 'InvalidDateRangeException';
  END IF;
  range_start := date_subtract(range_end, make_interval(days => range_days), 'UTC');

  RETURN QUERY WITH listeners AS (
    SELECT
      listener.id,
      settings.time_zone
    FROM
      (VALUES (requesting_user_id), (partner_id)) AS listener (id)
      JOIN private.listener_settings AS settings ON settings.listener_id = listener.id
    WHERE
      settings.time_zone IS NOT NULL
  ), hourly AS (
    SELECT
      listeners.id,
      extract(hour FROM plays.played_date_time AT TIME ZONE listeners.time_zone)::integer AS hour,
      min(plays.played_date_time) AS first_play,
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
  ), first_plays AS (
    SELECT hourly.id, min(hourly.first_play) AS played_at
    FROM hourly
    GROUP BY hourly.id
  ), averages AS (
    SELECT
      hours.hour,
      listeners.id,
      coalesce(hourly.duration_ms, 0)::double precision / coalesce(
        range_days,
        (range_end AT TIME ZONE listeners.time_zone)::date -
        (first_plays.played_at AT TIME ZONE listeners.time_zone)::date + 1,
        1
      ) AS average_ms
    FROM
      generate_series(0, 23) AS hours (hour)
      CROSS JOIN listeners
      LEFT JOIN hourly ON hourly.id = listeners.id AND hourly.hour = hours.hour
      LEFT JOIN first_plays ON first_plays.id = listeners.id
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
