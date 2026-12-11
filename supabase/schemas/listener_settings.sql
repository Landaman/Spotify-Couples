CREATE TABLE private.listener_settings (
  listener_id uuid PRIMARY KEY REFERENCES auth.users (id) ON UPDATE CASCADE ON DELETE CASCADE,
  time_zone text
);

ALTER TABLE private.listener_settings ENABLE ROW LEVEL SECURITY;

-- Returns the authenticated listener's time zone, or NULL if unconfigured
CREATE FUNCTION public.get_listener_time_zone () RETURNS text LANGUAGE sql STABLE SECURITY DEFINER
SET
  search_path = '' AS $$
  SELECT
    time_zone
  FROM
    private.listener_settings
  WHERE
    listener_id = auth.uid ();
$$;

-- Sets the authenticated listener's time zone. NULL clears the setting.
CREATE FUNCTION public.set_listener_time_zone (listener_time_zone text DEFAULT NULL) RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
BEGIN
  IF auth.uid () IS NULL THEN
    RAISE EXCEPTION 'Sign-in required'
      USING ERRCODE = '42501';
  END IF;

  IF listener_time_zone IS NOT NULL AND NOT EXISTS (
    SELECT
      1
    FROM
      pg_catalog.pg_timezone_names
    WHERE
      name = listener_time_zone AND (name = 'UTC' OR name LIKE '%/%')) THEN
    RAISE EXCEPTION 'Unknown IANA time zone'
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO private.listener_settings (listener_id, time_zone)
    VALUES (auth.uid (), listener_time_zone)
  ON CONFLICT (listener_id)
    DO UPDATE SET
      time_zone = EXCLUDED.time_zone;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.get_listener_time_zone ()
FROM
  public,
  anon;

REVOKE
EXECUTE ON FUNCTION public.set_listener_time_zone (text)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.get_listener_time_zone () TO authenticated;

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
