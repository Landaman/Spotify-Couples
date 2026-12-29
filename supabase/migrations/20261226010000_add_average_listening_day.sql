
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

-- Find a listener's plays by time, including their first recorded play
CREATE INDEX plays_user_id_played_date_time_idx ON public.plays (user_id, played_date_time);

-- The composite index also covers lookups by user alone
DROP INDEX public.plays_user_id_idx;
