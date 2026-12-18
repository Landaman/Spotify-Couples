ALTER TABLE public.listener_settings
  ADD COLUMN observed_time_zone text,
  ADD COLUMN observed_since timestamptz;

-- Sets the authenticated listener's time zone. NULL clears the setting.
CREATE OR REPLACE FUNCTION public.set_listener_time_zone (listener_time_zone text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER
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
      time_zone = EXCLUDED.time_zone,
      observed_time_zone = NULL,
      observed_since = NULL;
END;
$$;

DROP FUNCTION public.initialize_listener_time_zone (text);

CREATE TYPE public.listening_time_zone_action AS ENUM (
  'refresh',
  'suggest',
  'unsupported',
  'unchanged'
);

-- Track only the current run of visits outside the saved time zone
CREATE FUNCTION public.observe_listener_time_zone (listener_time_zone text, known_time_zone text) RETURNS public.listening_time_zone_action LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = ''
SET
  timezone = 'UTC' AS $$
DECLARE
  requesting_user_id uuid := auth.uid ();
  settings public.listener_settings%ROWTYPE;
BEGIN
  IF requesting_user_id IS NULL THEN
    RAISE EXCEPTION 'AuthenticationRequiredException'
      USING ERRCODE = '42501', DETAIL = 'Time zone observation requires authentication';
  END IF;

  -- Serialize concurrent visits so only one tab receives the suggestion
  SELECT
    *
  INTO settings
  FROM
    public.listener_settings
  WHERE
    listener_id = requesting_user_id
  FOR UPDATE;

  IF settings.time_zone IS NULL THEN
    IF NOT EXISTS (
      SELECT
        1
      FROM
        private.supported_listening_time_zones
      WHERE
        name = listener_time_zone) THEN
      RETURN 'unsupported'::public.listening_time_zone_action;
    END IF;

    -- A manual save can win a race to create the row. Refresh either way.
    INSERT INTO public.listener_settings (listener_id, time_zone)
      VALUES (requesting_user_id, listener_time_zone)
    ON CONFLICT (listener_id)
      DO UPDATE SET
        time_zone = EXCLUDED.time_zone
      WHERE
        listener_settings.time_zone IS NULL;

    RETURN 'refresh'::public.listening_time_zone_action;
  END IF;

  -- Reconcile a stale page before suggesting a change to a newer preference
  IF settings.time_zone IS DISTINCT FROM known_time_zone THEN
    RETURN 'refresh'::public.listening_time_zone_action;
  END IF;

  IF settings.time_zone = listener_time_zone THEN
    IF settings.observed_time_zone IS NOT NULL THEN
      UPDATE
        public.listener_settings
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
        public.listener_settings
      SET
        observed_since = NULL
      WHERE
        listener_id = settings.listener_id;
      RETURN 'suggest'::public.listening_time_zone_action;
    END IF;
  ELSIF EXISTS (
    SELECT
      1
    FROM
      private.supported_listening_time_zones
    WHERE
      name = listener_time_zone) THEN
    UPDATE
      public.listener_settings
    SET
      observed_time_zone = listener_time_zone,
      observed_since = now()
    WHERE
      listener_id = settings.listener_id;
  END IF;

  RETURN 'unchanged'::public.listening_time_zone_action;
END;
$$;

REVOKE
EXECUTE ON FUNCTION public.observe_listener_time_zone (text, text)
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.observe_listener_time_zone (text, text) TO authenticated;
