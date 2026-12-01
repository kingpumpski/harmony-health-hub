-- Remove non-row-level client privileges from the public data API roles.
--
-- RLS does not apply to TRUNCATE, and table-level MAINTAIN, REFERENCES and
-- TRIGGER privileges are not part of the application's client access model.
-- Authenticated clients retain row-level DML privileges where existing
-- migrations grant them; RLS remains the authorization boundary.
--
-- Anonymous clients have no allow policies on public base tables in the live
-- catalog. Public/anonymous workflows must use explicitly reviewed RPCs.
--
-- This is a forward-only correction. Validate on an isolated Supabase replay
-- before any production deployment.

BEGIN;

DO $preflight$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'anon')
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'authenticated')
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'postgres')
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'supabase_admin')
  THEN
    RAISE EXCEPTION
      'Cannot harden public default privileges: required Supabase roles are missing.';
  END IF;

  IF pg_catalog.to_regnamespace('public') IS NULL THEN
    RAISE EXCEPTION
      'Cannot harden public default privileges: public schema is missing.';
  END IF;
END;
$preflight$;

-- Existing public tables: anonymous access is RPC-only; authenticated
-- row-level DML grants are preserved, but RLS-bypassing/DDL-like privileges
-- are removed.
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE TRUNCATE, REFERENCES, TRIGGER, MAINTAIN
  ON ALL TABLES IN SCHEMA public
  FROM authenticated;

-- Existing public sequences are not exposed to anonymous clients.
REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM anon;

-- Future tables created by either supported migration owner must not receive
-- automatic anonymous table privileges.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
  REVOKE ALL ON TABLES FROM anon;

-- Future authenticated table grants remain limited to row-level operations;
-- RLS must be enabled and policies must authorize each operation.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE TRUNCATE, REFERENCES, TRIGGER, MAINTAIN ON TABLES FROM authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
  REVOKE TRUNCATE, REFERENCES, TRIGGER, MAINTAIN ON TABLES FROM authenticated;

-- Future sequences are not directly available to anonymous clients.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON SEQUENCES FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
  REVOKE ALL ON SEQUENCES FROM anon;

-- New RPCs must explicitly grant EXECUTE to the minimum required role.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM authenticated;

ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM authenticated;

COMMIT;
