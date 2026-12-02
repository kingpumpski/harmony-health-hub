BEGIN;
SELECT plan(7);

SELECT ok(
  (SELECT bool_and(c.relrowsecurity)
   FROM pg_class c
   JOIN pg_namespace n ON n.oid = c.relnamespace
   WHERE n.nspname = 'public'
     AND c.relname = ANY (ARRAY['lab_orders','lab_results']))
  AND (SELECT count(*) = 2
       FROM pg_class c
       JOIN pg_namespace n ON n.oid = c.relnamespace
       WHERE n.nspname = 'public'
         AND c.relname = ANY (ARRAY['lab_orders','lab_results'])),
  'RLS remains enabled on lab_orders and lab_results'
);

SELECT ok(
  has_table_privilege('authenticated','public.lab_orders','SELECT')
  AND has_table_privilege('authenticated','public.lab_results','SELECT'),
  'authenticated users retain laboratory order and result reads'
);

SELECT ok(
  NOT (
    has_table_privilege('authenticated','public.lab_orders','INSERT')
    OR has_table_privilege('authenticated','public.lab_orders','UPDATE')
    OR has_table_privilege('authenticated','public.lab_orders','DELETE')
    OR has_table_privilege('authenticated','public.lab_orders','TRUNCATE')
    OR has_table_privilege('authenticated','public.lab_orders','REFERENCES')
    OR has_table_privilege('authenticated','public.lab_orders','TRIGGER')
    OR has_table_privilege('authenticated','public.lab_orders','MAINTAIN')
    OR has_table_privilege('authenticated','public.lab_results','INSERT')
    OR has_table_privilege('authenticated','public.lab_results','UPDATE')
    OR has_table_privilege('authenticated','public.lab_results','DELETE')
    OR has_table_privilege('authenticated','public.lab_results','TRUNCATE')
    OR has_table_privilege('authenticated','public.lab_results','REFERENCES')
    OR has_table_privilege('authenticated','public.lab_results','TRIGGER')
    OR has_table_privilege('authenticated','public.lab_results','MAINTAIN')
  ),
  'authenticated has SELECT-only table privileges on laboratory orders and results'
);

SELECT ok(
  NOT (
    has_table_privilege('anon','public.lab_orders','SELECT')
    OR has_table_privilege('anon','public.lab_orders','INSERT')
    OR has_table_privilege('anon','public.lab_orders','UPDATE')
    OR has_table_privilege('anon','public.lab_orders','DELETE')
    OR has_table_privilege('anon','public.lab_orders','TRUNCATE')
    OR has_table_privilege('anon','public.lab_orders','REFERENCES')
    OR has_table_privilege('anon','public.lab_orders','TRIGGER')
    OR has_table_privilege('anon','public.lab_orders','MAINTAIN')
    OR has_table_privilege('anon','public.lab_results','SELECT')
    OR has_table_privilege('anon','public.lab_results','INSERT')
    OR has_table_privilege('anon','public.lab_results','UPDATE')
    OR has_table_privilege('anon','public.lab_results','DELETE')
    OR has_table_privilege('anon','public.lab_results','TRUNCATE')
    OR has_table_privilege('anon','public.lab_results','REFERENCES')
    OR has_table_privilege('anon','public.lab_results','TRIGGER')
    OR has_table_privilege('anon','public.lab_results','MAINTAIN')
  ),
  'anon has no table privileges on laboratory orders or results'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM pg_policy p
    WHERE p.polrelid IN ('public.lab_orders'::regclass,'public.lab_results'::regclass)
      AND p.polcmd <> 'r'
  )
  AND EXISTS (
    SELECT 1 FROM pg_policy p
    WHERE p.polrelid IN ('public.lab_orders'::regclass,'public.lab_results'::regclass)
      AND p.polcmd = 'r'
      AND p.polroles = ARRAY['authenticated'::regrole::oid]
  ),
  'existing authenticated SELECT-only RLS policy model is preserved'
);

SELECT ok(
  has_table_privilege('service_role','public.lab_orders','SELECT')
  AND has_table_privilege('service_role','public.lab_orders','INSERT')
  AND has_table_privilege('service_role','public.lab_results','SELECT')
  AND has_table_privilege('service_role','public.lab_results','INSERT'),
  'service_role retains laboratory workflow read/write privileges'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    CROSS JOIN LATERAL aclexplode(coalesce(c.relacl, acldefault('r',c.relowner))) acl
    WHERE n.nspname='public'
      AND c.relname IN ('lab_orders','lab_results')
      AND acl.grantee=0
  ),
  'PUBLIC has no direct ACL entries on laboratory orders or results'
);

SELECT * FROM finish();
ROLLBACK;
