CREATE OR REPLACE FUNCTION public.process_spotify_refresh_token (refresh_token text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
DECLARE
  requesting_user_id uuid := auth.uid ();
  secret_name text;
  secret_id uuid;
BEGIN
  -- Before we insert into the vault, ensure the token is valid
  IF private.get_access_token_header (refresh_token) IS NULL THEN
    RAISE EXCEPTION 'InvalidRefreshTokenException'
      USING detail = 'The provided refresh token is invalid';
    END IF;

    -- Serialize Vault writes from concurrent token saves for this user
    PERFORM
      pg_advisory_xact_lock(hashtextextended('spotify-token-save:' || requesting_user_id::text, 0));
    secret_name := requesting_user_id || '_spotify_code';
    -- We need the ID if we're going to update
    SELECT
      id INTO secret_id
    FROM
      vault.secrets
    WHERE
      name = secret_name;
    -- Update or create the secret as necessary
    IF NOT FOUND THEN
      PERFORM
        vault.create_secret (refresh_token, secret_name);
    ELSE
      PERFORM
        vault.update_secret (secret_id, refresh_token, secret_name);
    END IF;
    -- Signal back to the client whether the user needs a refresh
    RETURN private.user_needs_play_refresh (requesting_user_id);
END;
$$;
