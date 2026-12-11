CREATE TABLE private.listener_settings (
  listener_id uuid PRIMARY KEY REFERENCES auth.users (id) ON UPDATE CASCADE ON DELETE CASCADE,
  time_zone text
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
      time_zone = EXCLUDED.time_zone;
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
