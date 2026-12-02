-- Keep the operational audit stream readable only through its RLS-governed
-- authenticated SELECT surface. Audit writes are performed by the existing
-- SECURITY DEFINER trigger/helper path, not direct client table mutations.
BEGIN;

REVOKE ALL PRIVILEGES ON TABLE public.audit_logs
  FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE public.audit_logs TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
