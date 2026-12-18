CREATE TABLE private.listener_settings (
  listener_id uuid PRIMARY KEY REFERENCES auth.users (id) ON UPDATE CASCADE ON DELETE CASCADE,
  time_zone text,
  observed_time_zone text,
  observed_since timestamptz
);

ALTER TABLE private.listener_settings ENABLE ROW LEVEL SECURITY;

CREATE TYPE public.listener_settings AS (time_zone text);

-- Returns the authenticated listener's settings, with NULL fields for unset preferences
CREATE FUNCTION public.get_listener_settings () RETURNS public.listener_settings LANGUAGE sql STABLE SECURITY DEFINER
SET
  search_path = '' AS $$
  SELECT
    ROW (settings.time_zone)::public.listener_settings
  FROM (
    SELECT
      auth.uid () AS listener_id) AS listener
  LEFT JOIN private.listener_settings AS settings USING (listener_id);
$$;

-- Sets the authenticated listener's time zone. NULL clears the setting.
CREATE FUNCTION public.set_listener_time_zone (listener_time_zone text DEFAULT NULL) RETURNS void LANGUAGE plpgsql SECURITY DEFINER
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

REVOKE
EXECUTE ON FUNCTION public.get_listener_settings ()
FROM
  public,
  anon;

REVOKE
EXECUTE ON FUNCTION public.set_listener_time_zone (text)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_listener_settings () TO authenticated;

GRANT
EXECUTE ON FUNCTION public.set_listener_time_zone (text) TO authenticated;

-- Saves a detected time zone only while the authenticated listener's setting is unset
CREATE FUNCTION public.initialize_listener_time_zone (listener_time_zone text) RETURNS boolean LANGUAGE sql SECURITY DEFINER
SET
  search_path = '' AS $$
  WITH initialized AS (
INSERT INTO private.listener_settings (listener_id, time_zone)
    SELECT
      auth.uid (),
      name
    FROM
      pg_catalog.pg_timezone_names
    WHERE
      auth.uid () IS NOT NULL
      AND name = listener_time_zone
      AND (name = 'UTC'
        OR name LIKE '%/%')
    ON CONFLICT (listener_id)
      DO UPDATE SET
        time_zone = EXCLUDED.time_zone
      WHERE
        listener_settings.time_zone IS NULL
      RETURNING
        1)
      SELECT
        EXISTS (
          SELECT
            1
          FROM
            initialized);
$$;

REVOKE
EXECUTE ON FUNCTION public.initialize_listener_time_zone (text)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.initialize_listener_time_zone (text) TO authenticated;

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
