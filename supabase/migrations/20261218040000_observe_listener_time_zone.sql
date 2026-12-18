ALTER TABLE private.listener_settings
  ADD COLUMN observed_time_zone text,
  ADD COLUMN observed_since timestamptz;

-- Sets the authenticated listener's time zone. NULL clears the setting.
CREATE OR REPLACE FUNCTION public.set_listener_time_zone (listener_time_zone text DEFAULT NULL) RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
BEGIN
  IF listener_time_zone IS NOT NULL AND NOT EXISTS (
    SELECT
      1
    FROM
      pg_catalog.pg_timezone_names
    WHERE
      name = listener_time_zone AND (name = 'UTC' OR name LIKE '%/%')) THEN
    RAISE EXCEPTION 'InvalidTimeZoneException'
      USING ERRCODE = '22023', DETAIL = 'The submitted time zone is not a supported IANA identifier';
  END IF;

  INSERT INTO private.listener_settings (listener_id, time_zone)
    VALUES (auth.uid (), listener_time_zone)
  ON CONFLICT (listener_id)
    DO UPDATE SET
      time_zone = EXCLUDED.time_zone,
      observed_time_zone = NULL,
      observed_since = NULL;
END;
$$;

-- Track only the current run of visits outside the saved time zone
CREATE FUNCTION public.observe_listener_time_zone (listener_time_zone text) RETURNS text LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = ''
SET
  timezone = 'UTC' AS $$
DECLARE
  settings private.listener_settings%ROWTYPE;
BEGIN
  -- Serialize concurrent visits so only one tab receives the suggestion
  SELECT
    *
  INTO settings
  FROM
    private.listener_settings
  WHERE
    listener_id = auth.uid ()
  FOR UPDATE;

  IF settings.time_zone IS NULL THEN
    IF public.initialize_listener_time_zone (listener_time_zone) THEN
      RETURN 'initialized';
    END IF;
    RETURN 'unchanged';
  END IF;

  IF settings.time_zone = listener_time_zone THEN
    IF settings.observed_time_zone IS NOT NULL THEN
      UPDATE
        private.listener_settings
      SET
        observed_time_zone = NULL,
        observed_since = NULL
      WHERE
        listener_id = settings.listener_id;
    END IF;
  ELSIF settings.observed_time_zone = listener_time_zone THEN
    -- A NULL start with a known zone means we already suggested it
    IF now() >= settings.observed_since + interval '1 month' THEN
      UPDATE
        private.listener_settings
      SET
        observed_since = NULL
      WHERE
        listener_id = settings.listener_id;
      RETURN 'suggest';
    END IF;
  ELSIF EXISTS (
    SELECT
      1
    FROM
      pg_catalog.pg_timezone_names
    WHERE
      name = listener_time_zone AND (name = 'UTC' OR name LIKE '%/%')) THEN
    UPDATE
      private.listener_settings
    SET
      observed_time_zone = listener_time_zone,
      observed_since = now()
    WHERE
      listener_id = settings.listener_id;
  END IF;

  RETURN 'unchanged';
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.observe_listener_time_zone (text)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.observe_listener_time_zone (text) TO authenticated;
