CREATE TYPE public.server_route_context AS (
  partner_profile public.profile,
  play_refresh_needed boolean,
  saved_listening_time_zone text
);

CREATE FUNCTION public.get_server_route_context (skip_play_refresh boolean) RETURNS public.server_route_context LANGUAGE plpgsql SECURITY DEFINER
SET
  search_path = '' AS $$
DECLARE
  result public.server_route_context;
  requesting_user_id uuid := auth.uid ();
BEGIN
  IF requesting_user_id IS NULL THEN
    RETURN result;
  END IF;

  result.partner_profile := public.get_partner_profile ();
  SELECT
    time_zone INTO result.saved_listening_time_zone
  FROM
    public.listener_settings
  WHERE
    listener_id = requesting_user_id;

  result.play_refresh_needed := NOT skip_play_refresh
    AND private.user_needs_play_refresh (requesting_user_id);

  RETURN result;
END;
$$;

-- HACK: This doesn't do anything, create a migration manually to edit these
REVOKE
EXECUTE ON FUNCTION public.get_server_route_context (boolean)
FROM
  public;

REVOKE
EXECUTE ON FUNCTION public.get_server_route_context (boolean)
FROM
  anon;

GRANT
EXECUTE ON FUNCTION public.get_server_route_context (boolean) TO authenticated;
