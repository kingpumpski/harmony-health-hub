BEGIN;
SELECT plan(8);

SELECT ok(
  pg_catalog.to_regprocedure('public.audit_clinical_record_change()') IS NOT NULL,
  'clinical change audit trigger function exists'
);

SELECT ok(
  pg_catalog.pg_get_functiondef('public.audit_clinical_record_change()'::regprocedure) ILIKE '%SECURITY DEFINER%',
  'clinical audit trigger remains SECURITY DEFINER'
);

SELECT ok(
  pg_catalog.pg_get_functiondef('public.audit_clinical_record_change()'::regprocedure) ILIKE '%SET search_path TO ''''%',
  'clinical audit trigger pins an empty search_path'
);

SELECT ok(
  pg_catalog.pg_get_functiondef('public.audit_clinical_record_change()'::regprocedure) ILIKE '%changed_fields%',
  'clinical audit records changed field names'
);

SELECT ok(
  pg_catalog.pg_get_functiondef('public.audit_clinical_record_change()'::regprocedure) NOT ILIKE '%''old''%' AND
  pg_catalog.pg_get_functiondef('public.audit_clinical_record_change()'::regprocedure) NOT ILIKE '%''new''%',
  'clinical audit payload does not include old/new row snapshots'
);

SELECT ok(
  NOT has_function_privilege('authenticated', 'public.audit_clinical_record_change()', 'EXECUTE'),
  'authenticated cannot invoke the trigger function directly'
);

SELECT ok(
  NOT has_function_privilege('anon', 'public.audit_clinical_record_change()', 'EXECUTE'),
  'anon cannot invoke the trigger function directly'
);

SELECT ok(
  (SELECT count(*) = 6
   FROM pg_catalog.pg_trigger t
   JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
   JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
   WHERE n.nspname = 'public'
     AND NOT t.tgisinternal
     AND t.tgfoid = 'public.audit_clinical_record_change()'::regprocedure),
  'all six original clinical audit triggers remain attached'
);

SELECT * FROM finish();
ROLLBACK;
