BEGIN;

SELECT plan(17);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.nursing_shift_handovers'::regclass),
  'nursing handovers retain row-level security'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.nursing_care_plans'::regclass),
  'nursing care plans retain row-level security'
);
SELECT ok(has_table_privilege('authenticated', 'public.nursing_shift_handovers', 'SELECT'),
  'authenticated users retain RLS-governed handover reads');
SELECT ok(has_table_privilege('authenticated', 'public.nursing_care_plans', 'SELECT'),
  'authenticated users retain RLS-governed care-plan reads');

SELECT ok(NOT has_table_privilege('authenticated', 'public.nursing_shift_handovers', 'INSERT')
          AND NOT has_table_privilege('authenticated', 'public.nursing_shift_handovers', 'UPDATE')
          AND NOT has_table_privilege('authenticated', 'public.nursing_shift_handovers', 'DELETE'),
  'authenticated users cannot directly mutate nursing handovers');
SELECT ok(NOT has_table_privilege('authenticated', 'public.nursing_care_plans', 'INSERT')
          AND NOT has_table_privilege('authenticated', 'public.nursing_care_plans', 'UPDATE')
          AND NOT has_table_privilege('authenticated', 'public.nursing_care_plans', 'DELETE'),
  'authenticated users cannot directly mutate nursing care plans');
SELECT ok(NOT has_table_privilege('anon', 'public.nursing_shift_handovers', 'SELECT')
          AND NOT has_table_privilege('anon', 'public.nursing_shift_handovers', 'INSERT')
          AND NOT has_table_privilege('anon', 'public.nursing_shift_handovers', 'UPDATE')
          AND NOT has_table_privilege('anon', 'public.nursing_shift_handovers', 'DELETE'),
  'anonymous users have no direct handover table privileges');
SELECT ok(NOT has_table_privilege('anon', 'public.nursing_care_plans', 'SELECT')
          AND NOT has_table_privilege('anon', 'public.nursing_care_plans', 'INSERT')
          AND NOT has_table_privilege('anon', 'public.nursing_care_plans', 'UPDATE')
          AND NOT has_table_privilege('anon', 'public.nursing_care_plans', 'DELETE'),
  'anonymous users have no direct care-plan table privileges');

SELECT ok(EXISTS (
  SELECT 1 FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND p.oid = 'public.create_nursing_shift_handover(uuid,text,text,text,text,boolean,uuid)'::regprocedure
    AND p.prosecdef AND p.proconfig @> ARRAY['search_path=pg_catalog, public']
), 'handover creation remains SECURITY DEFINER with a pinned search path');
SELECT ok(EXISTS (
  SELECT 1 FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND p.oid = 'public.acknowledge_nursing_handover(uuid)'::regprocedure
    AND p.prosecdef AND p.proconfig @> ARRAY['search_path=pg_catalog, public']
), 'handover acknowledgement remains SECURITY DEFINER with a pinned search path');
SELECT ok(EXISTS (
  SELECT 1 FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND p.oid = 'public.create_nursing_care_plan(uuid,text,text,text,text,uuid,uuid)'::regprocedure
    AND p.prosecdef AND p.proconfig @> ARRAY['search_path=pg_catalog, public']
), 'care-plan creation remains SECURITY DEFINER with a pinned search path');

SELECT ok(has_function_privilege('authenticated', 'public.create_nursing_shift_handover(uuid,text,text,text,text,boolean,uuid)', 'EXECUTE')
          AND has_function_privilege('authenticated', 'public.acknowledge_nursing_handover(uuid)', 'EXECUTE')
          AND has_function_privilege('authenticated', 'public.create_nursing_care_plan(uuid,text,text,text,text,uuid,uuid)', 'EXECUTE'),
  'authenticated users retain the approved nursing workflow RPC entry points');
SELECT ok(NOT has_function_privilege('anon', 'public.create_nursing_shift_handover(uuid,text,text,text,text,boolean,uuid)', 'EXECUTE')
          AND NOT has_function_privilege('anon', 'public.acknowledge_nursing_handover(uuid)', 'EXECUTE')
          AND NOT has_function_privilege('anon', 'public.create_nursing_care_plan(uuid,text,text,text,text,uuid,uuid)', 'EXECUTE'),
  'anonymous users cannot execute nursing workflow RPCs');

SELECT ok(EXISTS (
  SELECT 1 FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'nursing_shift_handovers'
    AND column_name = 'ward_id' AND data_type = 'uuid' AND is_nullable = 'YES'
), 'handover ward association is present before direct-write lockdown');
SELECT ok(EXISTS (
  SELECT 1 FROM pg_constraint
  WHERE conrelid = 'public.nursing_shift_handovers'::regclass
    AND conname = 'nursing_shift_handovers_ward_id_fkey'
    AND contype = 'f' AND confrelid = 'public.ward_units'::regclass
    AND convalidated AND confdeltype = 'n'
), 'handover ward link references ward_units and preserves history on ward deletion');

SELECT ok(
  NOT has_table_privilege('authenticated', 'public.nursing_shift_handovers', 'TRUNCATE')
  AND NOT has_table_privilege('authenticated', 'public.nursing_shift_handovers', 'REFERENCES')
  AND NOT has_table_privilege('authenticated', 'public.nursing_shift_handovers', 'TRIGGER')
  AND NOT has_table_privilege('authenticated', 'public.nursing_shift_handovers', 'MAINTAIN')
  AND NOT has_table_privilege('authenticated', 'public.nursing_care_plans', 'TRUNCATE')
  AND NOT has_table_privilege('authenticated', 'public.nursing_care_plans', 'REFERENCES')
  AND NOT has_table_privilege('authenticated', 'public.nursing_care_plans', 'TRIGGER')
  AND NOT has_table_privilege('authenticated', 'public.nursing_care_plans', 'MAINTAIN'),
  'authenticated users have no elevated table privileges on nursing lifecycle tables'
);
SELECT ok(
  NOT has_table_privilege('anon', 'public.nursing_shift_handovers', 'TRUNCATE')
  AND NOT has_table_privilege('anon', 'public.nursing_shift_handovers', 'REFERENCES')
  AND NOT has_table_privilege('anon', 'public.nursing_shift_handovers', 'TRIGGER')
  AND NOT has_table_privilege('anon', 'public.nursing_shift_handovers', 'MAINTAIN')
  AND NOT has_table_privilege('anon', 'public.nursing_care_plans', 'TRUNCATE')
  AND NOT has_table_privilege('anon', 'public.nursing_care_plans', 'REFERENCES')
  AND NOT has_table_privilege('anon', 'public.nursing_care_plans', 'TRIGGER')
  AND NOT has_table_privilege('anon', 'public.nursing_care_plans', 'MAINTAIN'),
  'anonymous and PUBLIC-inherited roles have no elevated table privileges on nursing lifecycle tables'
);

SELECT * FROM finish();
ROLLBACK;
