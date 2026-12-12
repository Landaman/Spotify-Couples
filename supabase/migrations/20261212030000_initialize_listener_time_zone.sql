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
