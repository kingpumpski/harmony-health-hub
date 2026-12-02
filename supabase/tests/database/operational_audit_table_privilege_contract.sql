BEGIN;
SELECT plan(7);

SELECT ok(
  has_table_privilege('authenticated', 'public.audit_logs', 'SELECT'),
  'authenticated users retain the RLS-governed audit read surface'
);

SELECT ok(
  NOT (
    has_table_privilege('authenticated', 'public.audit_logs', 'INSERT')
    OR has_table_privilege('authenticated', 'public.audit_logs', 'UPDATE')
    OR has_table_privilege('authenticated', 'public.audit_logs', 'DELETE')
    OR has_table_privilege('authenticated', 'public.audit_logs', 'TRUNCATE')
    OR has_table_privilege('authenticated', 'public.audit_logs', 'REFERENCES')
    OR has_table_privilege('authenticated', 'public.audit_logs', 'TRIGGER')
    OR has_table_privilege('authenticated', 'public.audit_logs', 'MAINTAIN')
  ),
  'authenticated has SELECT only on audit_logs'
);

SELECT ok(
  NOT (
    has_table_privilege('anon', 'public.audit_logs', 'SELECT')
    OR has_table_privilege('anon', 'public.audit_logs', 'INSERT')
    OR has_table_privilege('anon', 'public.audit_logs', 'UPDATE')
    OR has_table_privilege('anon', 'public.audit_logs', 'DELETE')
    OR has_table_privilege('anon', 'public.audit_logs', 'TRUNCATE')
    OR has_table_privilege('anon', 'public.audit_logs', 'REFERENCES')
    OR has_table_privilege('anon', 'public.audit_logs', 'TRIGGER')
    OR has_table_privilege('anon', 'public.audit_logs', 'MAINTAIN')
  ),
  'anon has no audit_logs table privileges'
);

SELECT ok(
  (SELECT c.relrowsecurity
   FROM pg_class c
   JOIN pg_namespace n ON n.oid = c.relnamespace
   WHERE n.nspname = 'public' AND c.relname = 'audit_logs'),
  'RLS remains enabled on audit_logs'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'audit_logs'
      AND policyname = 'admins_read_audit_logs'
      AND cmd = 'SELECT'
      AND roles @> ARRAY['authenticated']::name[]
  ),
  'the existing administrator-only SELECT policy remains present'
);

SELECT ok(
  has_table_privilege('service_role', 'public.audit_logs', 'SELECT')
  AND has_table_privilege('service_role', 'public.audit_logs', 'INSERT'),
  'service_role audit workflow privileges remain available'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    CROSS JOIN LATERAL aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) acl
    WHERE n.nspname = 'public'
      AND c.relname = 'audit_logs'
      AND acl.grantee = 0
  ),
  'PUBLIC has no direct audit_logs ACL entry'
);

SELECT * FROM finish();
ROLLBACK;
