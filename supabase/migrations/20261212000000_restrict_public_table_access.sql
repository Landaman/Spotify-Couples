-- Require explicit client grants for tables created by migrations
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated;

REVOKE ALL ON TABLE
  public.albums,
  public.artists,
  public.tracks,
  public.plays,
  public.pairings,
  public.pairing_codes
FROM PUBLIC, anon, authenticated;

DROP POLICY "Enable users to view their pairing" ON public.pairings;

-- Realtime checks the subscriber's code and expiration as the authenticated user
GRANT SELECT ON TABLE public.pairing_codes TO authenticated;
