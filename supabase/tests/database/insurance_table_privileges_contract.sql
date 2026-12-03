BEGIN;

SELECT plan(17);

-- No anonymous role should retain any direct table privilege on insurance data.
SELECT is(
  (SELECT count(*)::integer
   FROM pg_class c
   JOIN pg_namespace n ON n.oid = c.relnamespace
   CROSS JOIN LATERAL aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
   WHERE n.nspname = 'public'
     AND c.relname IN ('insurance_cases','insurance_claims','insurance_companies','insurance_service_tariffs')
     AND a.grantee = 'anon'::regrole),
  0,
  'anonymous role has no direct ACL entries on insurance tables'
);

-- Claims and cases remain readable to authenticated users through RLS, but
-- cannot be directly mutated or structurally altered.
SELECT ok(has_table_privilege('authenticated','public.insurance_cases','SELECT'), 'authenticated can read insurance cases under RLS');
SELECT ok(has_table_privilege('authenticated','public.insurance_claims','SELECT'), 'authenticated can read insurance claims under RLS');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_cases','INSERT'), 'insurance cases cannot be directly inserted');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_cases','UPDATE'), 'insurance cases cannot be directly updated');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_cases','DELETE'), 'insurance cases cannot be directly deleted');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_claims','INSERT'), 'insurance claims cannot be directly inserted');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_claims','UPDATE'), 'insurance claims cannot be directly updated');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_claims','DELETE'), 'insurance claims cannot be directly deleted');

-- Neither client role may truncate or maintain protected insurance relations.
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_cases','TRUNCATE'), 'authenticated cannot truncate insurance cases');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_claims','TRUNCATE'), 'authenticated cannot truncate insurance claims');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_companies','TRUNCATE'), 'authenticated cannot truncate insurer master data');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_service_tariffs','TRUNCATE'), 'authenticated cannot truncate insurance tariffs');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_cases','MAINTAIN'), 'authenticated cannot maintain insurance cases');
SELECT ok(NOT has_table_privilege('authenticated','public.insurance_claims','MAINTAIN'), 'authenticated cannot maintain insurance claims');

-- Preserve direct CRUD used by the existing administrator/accountant master-data UI.
SELECT ok(has_table_privilege('authenticated','public.insurance_companies','INSERT')
      AND has_table_privilege('authenticated','public.insurance_companies','UPDATE')
      AND has_table_privilege('authenticated','public.insurance_companies','DELETE'),
      'authenticated insurer-master CRUD contract is preserved');
SELECT ok(has_table_privilege('authenticated','public.insurance_service_tariffs','INSERT')
      AND has_table_privilege('authenticated','public.insurance_service_tariffs','UPDATE')
      AND has_table_privilege('authenticated','public.insurance_service_tariffs','DELETE'),
      'authenticated tariff CRUD contract is preserved');

SELECT * FROM finish();
ROLLBACK;
