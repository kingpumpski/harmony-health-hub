BEGIN;
SELECT plan(7);

SELECT ok(
  (SELECT bool_and(c.relrowsecurity)
   FROM pg_class c
   JOIN pg_namespace n ON n.oid=c.relnamespace
   WHERE n.nspname='public'
     AND c.relname = ANY(ARRAY['medication_administrations','prescriptions','pharmacy_inventory']))
  AND (SELECT count(*)=3
       FROM pg_class c
       JOIN pg_namespace n ON n.oid=c.relnamespace
       WHERE n.nspname='public'
         AND c.relname = ANY(ARRAY['medication_administrations','prescriptions','pharmacy_inventory'])),
  'RLS remains enabled on medication administrations, prescriptions and pharmacy inventory'
);

SELECT ok(
  has_table_privilege('authenticated','public.medication_administrations','SELECT')
  AND has_table_privilege('authenticated','public.prescriptions','SELECT')
  AND has_table_privilege('authenticated','public.pharmacy_inventory','SELECT'),
  'authenticated users retain the three medication read surfaces'
);

SELECT ok(
  NOT (
    has_table_privilege('authenticated','public.medication_administrations','INSERT')
    OR has_table_privilege('authenticated','public.medication_administrations','UPDATE')
    OR has_table_privilege('authenticated','public.medication_administrations','DELETE')
    OR has_table_privilege('authenticated','public.medication_administrations','TRUNCATE')
    OR has_table_privilege('authenticated','public.medication_administrations','REFERENCES')
    OR has_table_privilege('authenticated','public.medication_administrations','TRIGGER')
    OR has_table_privilege('authenticated','public.medication_administrations','MAINTAIN')
    OR has_table_privilege('authenticated','public.prescriptions','INSERT')
    OR has_table_privilege('authenticated','public.prescriptions','UPDATE')
    OR has_table_privilege('authenticated','public.prescriptions','DELETE')
    OR has_table_privilege('authenticated','public.prescriptions','TRUNCATE')
    OR has_table_privilege('authenticated','public.prescriptions','REFERENCES')
    OR has_table_privilege('authenticated','public.prescriptions','TRIGGER')
    OR has_table_privilege('authenticated','public.prescriptions','MAINTAIN')
    OR has_table_privilege('authenticated','public.pharmacy_inventory','INSERT')
    OR has_table_privilege('authenticated','public.pharmacy_inventory','UPDATE')
    OR has_table_privilege('authenticated','public.pharmacy_inventory','DELETE')
    OR has_table_privilege('authenticated','public.pharmacy_inventory','TRUNCATE')
    OR has_table_privilege('authenticated','public.pharmacy_inventory','REFERENCES')
    OR has_table_privilege('authenticated','public.pharmacy_inventory','TRIGGER')
    OR has_table_privilege('authenticated','public.pharmacy_inventory','MAINTAIN')
  ),
  'authenticated has SELECT-only table privileges on the three medication tables'
);

SELECT ok(
  NOT (
    has_table_privilege('anon','public.medication_administrations','SELECT')
    OR has_table_privilege('anon','public.medication_administrations','INSERT')
    OR has_table_privilege('anon','public.medication_administrations','UPDATE')
    OR has_table_privilege('anon','public.medication_administrations','DELETE')
    OR has_table_privilege('anon','public.medication_administrations','TRUNCATE')
    OR has_table_privilege('anon','public.medication_administrations','REFERENCES')
    OR has_table_privilege('anon','public.medication_administrations','TRIGGER')
    OR has_table_privilege('anon','public.medication_administrations','MAINTAIN')
    OR has_table_privilege('anon','public.prescriptions','SELECT')
    OR has_table_privilege('anon','public.prescriptions','INSERT')
    OR has_table_privilege('anon','public.prescriptions','UPDATE')
    OR has_table_privilege('anon','public.prescriptions','DELETE')
    OR has_table_privilege('anon','public.prescriptions','TRUNCATE')
    OR has_table_privilege('anon','public.prescriptions','REFERENCES')
    OR has_table_privilege('anon','public.prescriptions','TRIGGER')
    OR has_table_privilege('anon','public.prescriptions','MAINTAIN')
    OR has_table_privilege('anon','public.pharmacy_inventory','SELECT')
    OR has_table_privilege('anon','public.pharmacy_inventory','INSERT')
    OR has_table_privilege('anon','public.pharmacy_inventory','UPDATE')
    OR has_table_privilege('anon','public.pharmacy_inventory','DELETE')
    OR has_table_privilege('anon','public.pharmacy_inventory','TRUNCATE')
    OR has_table_privilege('anon','public.pharmacy_inventory','REFERENCES')
    OR has_table_privilege('anon','public.pharmacy_inventory','TRIGGER')
    OR has_table_privilege('anon','public.pharmacy_inventory','MAINTAIN')
  ),
  'anon has no table privileges on the three medication tables'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_policy WHERE polrelid='public.medication_administrations'::regclass AND polcmd='*')
  AND NOT EXISTS (SELECT 1 FROM pg_policy WHERE polrelid='public.prescriptions'::regclass AND polcmd<>'r')
  AND EXISTS (SELECT 1 FROM pg_policy WHERE polrelid='public.pharmacy_inventory'::regclass AND polcmd='r'),
  'existing medication and inventory RLS policies are retained'
);

SELECT ok(
  has_table_privilege('service_role','public.medication_administrations','SELECT')
  AND has_table_privilege('service_role','public.medication_administrations','INSERT')
  AND has_table_privilege('service_role','public.prescriptions','SELECT')
  AND has_table_privilege('service_role','public.prescriptions','INSERT')
  AND has_table_privilege('service_role','public.pharmacy_inventory','SELECT')
  AND has_table_privilege('service_role','public.pharmacy_inventory','INSERT'),
  'service_role retains medication and inventory workflow privileges'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n ON n.oid=c.relnamespace
    CROSS JOIN LATERAL aclexplode(coalesce(c.relacl,acldefault('r',c.relowner))) acl
    WHERE n.nspname='public'
      AND c.relname=ANY(ARRAY['medication_administrations','prescriptions','pharmacy_inventory'])
      AND acl.grantee=0
  ),
  'PUBLIC has no direct ACL entries on the three medication tables'
);

SELECT * FROM finish();
ROLLBACK;
