CREATE TYPE public.profile AS (
  id uuid,
  name text,
  spotify_id text,
  picture_url text
);

CREATE FUNCTION public.get_partner_profile () RETURNS public.profile LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
DECLARE
  result public.profile;
BEGIN
  SELECT
    id,
    raw_user_meta_data ->> 'name',
    raw_user_meta_data ->> 'provider_id',
    raw_user_meta_data ->> 'picture' INTO result
  FROM
    auth.users
  WHERE
    id = private.get_partner_id ();

  RETURN result;
END;
$$;

-- HACK: This doesn't do anything, create a migration manually to edit these
REVOKE
EXECUTE ON FUNCTION public.get_partner_profile ()
FROM
  public;

REVOKE
EXECUTE ON FUNCTION public.get_partner_profile ()
FROM
  anon;

GRANT
EXECUTE ON FUNCTION public.get_partner_profile () TO authenticated;

-- Permanently deletes the authenticated user's account and stored Spotify token
CREATE FUNCTION public.delete_account () RETURNS void LANGUAGE plpgsql SECURITY DEFINER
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

REVOKE
EXECUTE ON FUNCTION public.delete_account ()
FROM
  public,
  anon;

GRANT
EXECUTE ON FUNCTION public.delete_account () TO authenticated;
