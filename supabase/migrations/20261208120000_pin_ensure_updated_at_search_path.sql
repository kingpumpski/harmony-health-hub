-- Pin the shared timestamp trigger helper to an empty search_path.
-- The function only assigns NEW.updated_at = now(); all referenced built-ins
-- remain available from pg_catalog. This is a forward-only hardening change.
BEGIN;

ALTER FUNCTION public.ensure_updated_at()
  SET search_path = '';

NOTIFY pgrst, 'reload schema';

COMMIT;
