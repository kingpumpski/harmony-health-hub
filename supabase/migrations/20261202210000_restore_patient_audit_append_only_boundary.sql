-- Restore the append-only application boundary for patient audit history.
-- Patient-row triggers write audit entries as their SECURITY DEFINER owner;
-- application users and administrators consume the audit stream read-only.
BEGIN;

DROP POLICY IF EXISTS "admin insert patient audit" ON public.patient_audit_log;
DROP POLICY IF EXISTS "admin update patient audit" ON public.patient_audit_log;
DROP POLICY IF EXISTS "admin delete patient audit" ON public.patient_audit_log;

REVOKE ALL PRIVILEGES ON TABLE public.patient_audit_log
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE public.patient_audit_log TO authenticated;

COMMIT;
