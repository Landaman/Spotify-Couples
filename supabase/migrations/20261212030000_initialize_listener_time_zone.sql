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

-- Saves a detected time zone only while the authenticated listener's setting is unset
CREATE OR REPLACE FUNCTION public.initialize_listener_time_zone (listener_time_zone text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
DECLARE
  requesting_user_id uuid := auth.uid ();
BEGIN
  IF requesting_user_id IS NULL THEN
    RAISE EXCEPTION 'Time zone initialization requires authentication'
      USING ERRCODE = '42501';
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
