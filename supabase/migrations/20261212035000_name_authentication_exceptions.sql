CREATE OR REPLACE FUNCTION public.initialize_listener_time_zone (listener_time_zone text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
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

CREATE OR REPLACE FUNCTION public.delete_account () RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
DECLARE
  requesting_user_id uuid := auth.uid ();
BEGIN
  IF requesting_user_id IS NULL THEN
    RAISE EXCEPTION 'AuthenticationRequiredException'
      USING ERRCODE = '42501', DETAIL = 'Account deletion requires authentication';
  END IF;
  -- Let an in-flight Spotify import finish before removing the account
  PERFORM
    pg_advisory_xact_lock(private.play_refresh_lock_key (requesting_user_id));
  -- Auth and application foreign keys cascade to sessions, plays and pairings
  DELETE FROM auth.users
  WHERE id = requesting_user_id;

  DELETE FROM vault.secrets
  WHERE name = requesting_user_id || '_spotify_code';
END;
$$;
