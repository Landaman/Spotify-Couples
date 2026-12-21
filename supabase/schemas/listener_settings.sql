CREATE TABLE public.listener_settings (
  listener_id uuid PRIMARY KEY REFERENCES auth.users (id) ON UPDATE CASCADE ON DELETE CASCADE,
  time_zone text
);

ALTER TABLE public.listener_settings ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.listener_settings
FROM
  public,
  anon,
  authenticated;

-- Exclude duplicate time zone trees shipped by some PostgreSQL installations
CREATE VIEW private.supported_listening_time_zones AS
SELECT
  name
FROM
  pg_catalog.pg_timezone_names
WHERE
  name = 'UTC' OR (name LIKE '%/%' AND name NOT LIKE 'posix/%' AND name NOT LIKE 'right/%');

REVOKE ALL ON TABLE private.supported_listening_time_zones
FROM
  public,
  anon,
  authenticated;

CREATE TYPE public.listener_settings_result AS (
  time_zone text,
  supported_time_zones text[]
);

-- Returns the authenticated listener's settings, with NULL fields for unset preferences
CREATE FUNCTION public.get_listener_settings () RETURNS public.listener_settings_result LANGUAGE sql STABLE SECURITY DEFINER
SET
  search_path = '' AS $$
  SELECT
    settings.time_zone,
    ARRAY (
      SELECT
        name
      FROM
        private.supported_listening_time_zones
      ORDER BY
        name <> 'UTC',
        name)
  FROM (
    SELECT
      auth.uid () AS listener_id) AS listener
  LEFT JOIN public.listener_settings AS settings USING (listener_id);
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
      private.supported_listening_time_zones
    WHERE
      name = listener_time_zone) THEN
    RAISE EXCEPTION 'InvalidTimeZoneException'
      USING ERRCODE = '22023', DETAIL = 'The submitted time zone is not a supported IANA identifier';
  END IF;

  INSERT INTO public.listener_settings (listener_id, time_zone)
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
CREATE FUNCTION public.initialize_listener_time_zone (listener_time_zone text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
DECLARE
  requesting_user_id uuid := auth.uid ();
BEGIN
  IF requesting_user_id IS NULL THEN
    RAISE EXCEPTION 'AuthenticationRequiredException'
      USING ERRCODE = '42501', DETAIL = 'Time zone initialization requires authentication';
  END IF;

  IF NOT EXISTS (
    SELECT
      1
    FROM
      private.supported_listening_time_zones
    WHERE
      name = listener_time_zone) THEN
    RAISE EXCEPTION 'InvalidTimeZoneException'
      USING ERRCODE = '22023', DETAIL = 'The submitted time zone is not a supported IANA identifier';
  END IF;
  -- Check at write time so a concurrent manual save takes precedence
  INSERT INTO public.listener_settings (listener_id, time_zone)
    VALUES (requesting_user_id, listener_time_zone)
  ON CONFLICT (listener_id)
    DO UPDATE SET
      time_zone = EXCLUDED.time_zone
    WHERE
      listener_settings.time_zone IS NULL;

  RETURN FOUND;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.initialize_listener_time_zone (text)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.initialize_listener_time_zone (text) TO authenticated;
