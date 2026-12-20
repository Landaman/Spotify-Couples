ALTER TYPE public.listener_settings_result ADD ATTRIBUTE supported_time_zones text[];

-- Returns the authenticated listener's settings, with NULL fields for unset preferences
CREATE OR REPLACE FUNCTION public.get_listener_settings () RETURNS public.listener_settings_result LANGUAGE sql STABLE SECURITY DEFINER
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
CREATE OR REPLACE FUNCTION public.set_listener_time_zone (listener_time_zone text DEFAULT NULL) RETURNS void LANGUAGE plpgsql SECURITY DEFINER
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
