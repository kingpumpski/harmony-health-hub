BEGIN;

SELECT plan(9);

SELECT ok(
  NOT (
    has_table_privilege('anon', 'public.patient_audit_log', 'SELECT')
    OR has_table_privilege('anon', 'public.patient_audit_log', 'INSERT')
    OR has_table_privilege('anon', 'public.patient_audit_log', 'UPDATE')
    OR has_table_privilege('anon', 'public.patient_audit_log', 'DELETE')
    OR has_table_privilege('anon', 'public.patient_audit_log', 'TRUNCATE')
    OR has_table_privilege('anon', 'public.patient_audit_log', 'MAINTAIN')
  ),
  'anonymous role has no direct patient audit privileges'
);

SELECT ok(
  has_table_privilege('authenticated', 'public.patient_audit_log', 'SELECT'),
  'authenticated users retain patient audit read access'
);

SELECT ok(
  NOT (
    has_table_privilege('authenticated', 'public.patient_audit_log', 'INSERT')
    OR has_table_privilege('authenticated', 'public.patient_audit_log', 'UPDATE')
    OR has_table_privilege('authenticated', 'public.patient_audit_log', 'DELETE')
    OR has_table_privilege('authenticated', 'public.patient_audit_log', 'TRUNCATE')
    OR has_table_privilege('authenticated', 'public.patient_audit_log', 'MAINTAIN')
  ),
  'authenticated users cannot mutate or truncate patient audit history'
);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.patient_audit_log'::regclass),
  'patient audit RLS remains enabled'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='patient_audit_log'
      AND policyname='staff read patient audit' AND cmd='SELECT'
  ),
  'existing staff/admin audit read policy is preserved'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='patient_audit_log'
      AND cmd IN ('INSERT','UPDATE','DELETE','ALL')
  ),
  'no client write policy remains on the append-only audit table'
);

SELECT ok(
  has_table_privilege('service_role', 'public.patient_audit_log', 'SELECT')
  AND has_table_privilege('service_role', 'public.patient_audit_log', 'INSERT')
  AND has_table_privilege('service_role', 'public.patient_audit_log', 'UPDATE')
  AND has_table_privilege('service_role', 'public.patient_audit_log', 'DELETE'),
  'service role retains audit maintenance access'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_trigger t
    JOIN pg_class c ON c.oid=t.tgrelid
    JOIN pg_namespace n ON n.oid=c.relnamespace
    JOIN pg_proc p ON p.oid=t.tgfoid
    WHERE n.nspname='public' AND c.relname='patients'
      AND t.tgname='t_patient_audit_changes'
      AND p.proname='audit_patient_changes'
      AND NOT t.tgisinternal
  ),
  'patient row audit trigger remains attached'
);

SELECT ok(
  (SELECT prosecdef FROM pg_proc
   WHERE oid='public.audit_patient_changes()'::regprocedure),
  'patient audit trigger function remains SECURITY DEFINER'
);

SELECT * FROM finish();
ROLLBACK;
