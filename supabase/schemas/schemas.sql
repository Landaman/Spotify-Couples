CREATE SCHEMA IF NOT EXISTS public;

-- Require explicit client grants for tables created by migrations
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE ALL ON TABLES
FROM
  public,
  anon,
  authenticated;

-- This must be if not exists since this is the default schema
CREATE SCHEMA private;

ALTER DEFAULT privileges IN SCHEMA private
REVOKE
EXECUTE ON functions
FROM
  public;

ALTER DEFAULT privileges IN SCHEMA private
REVOKE
EXECUTE ON functions
FROM
  anon,
  authenticated;
