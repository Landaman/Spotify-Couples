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
    -- Serialize token writes with account deletion and reject deleted users' JWTs
    PERFORM
      id
    FROM
      auth.users
    WHERE
      id = requesting_user_id
    FOR KEY SHARE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Account no longer exists'
        USING ERRCODE = '42501';
    END IF;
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

-- Permanently deletes the authenticated user's account and stored Spotify token
CREATE FUNCTION public.delete_account () RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
DECLARE
  requesting_user_id uuid := auth.uid ();
BEGIN
  IF requesting_user_id IS NULL THEN
    RAISE EXCEPTION 'Account deletion requires authentication'
      USING ERRCODE = '42501';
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

REVOKE
EXECUTE ON FUNCTION public.delete_account ()
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.delete_account () TO authenticated;
