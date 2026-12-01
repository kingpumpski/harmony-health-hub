BEGIN;
SELECT plan(12);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.imaging_orders'::regclass),
  'imaging orders retain row-level security'
);
SELECT ok(
  has_table_privilege('authenticated','public.imaging_orders','SELECT')
  AND NOT has_table_privilege('authenticated','public.imaging_orders','INSERT')
  AND NOT has_table_privilege('authenticated','public.imaging_orders','UPDATE')
  AND NOT has_table_privilege('authenticated','public.imaging_orders','DELETE'),
  'authenticated imaging users retain reads but cannot directly mutate orders'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.triage_assessments'::regclass),
  'triage assessments retain row-level security'
);
SELECT ok(
  has_table_privilege('authenticated','public.triage_assessments','SELECT')
  AND NOT has_table_privilege('authenticated','public.triage_assessments','INSERT')
  AND NOT has_table_privilege('authenticated','public.triage_assessments','UPDATE')
  AND NOT has_table_privilege('authenticated','public.triage_assessments','DELETE'),
  'authenticated users retain triage reads but cannot directly mutate assessments'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.create_imaging_order_with_payment_gate(uuid,uuid,text,text,text,text,text,numeric)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
      AND position('Patient belongs to a different facility context' IN pg_catalog.pg_get_functiondef(p.oid))>0
  ),
  'imaging creation is SECURITY DEFINER with empty search_path and active-facility checks'
);
SELECT ok(
  has_function_privilege('authenticated','public.create_imaging_order_with_payment_gate(uuid,uuid,text,text,text,text,text,numeric)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_imaging_order_with_payment_gate(uuid,uuid,text,text,text,text,text,numeric)','EXECUTE'),
  'imaging creation RPC is authenticated-only'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.start_imaging_order(uuid)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
      AND position('Imaging order facility does not match patient facility' IN pg_catalog.pg_get_functiondef(p.oid))>0
      AND position('s.facility_id IS DISTINCT FROM o.facility_id' IN pg_catalog.pg_get_functiondef(p.oid))>0
  ),
  'imaging start enforces patient/order/service-order facility lineage'
);
SELECT ok(
  has_function_privilege('authenticated','public.start_imaging_order(uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.start_imaging_order(uuid)','EXECUTE'),
  'imaging start RPC is authenticated-only'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.complete_imaging_order(uuid,text,text)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
      AND position('public.assert_patient_facility_context(o.patient_id)' IN pg_catalog.pg_get_functiondef(p.oid))>0
      AND position('Imaging order belongs to a different facility context' IN pg_catalog.pg_get_functiondef(p.oid))>0
  ),
  'imaging completion enforces patient and imaging-order facility lineage'
);
SELECT ok(
  has_function_privilege('authenticated','public.complete_imaging_order(uuid,text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.complete_imaging_order(uuid,text,text)','EXECUTE'),
  'imaging completion RPC is authenticated-only'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.record_triage_assessment(uuid,integer,integer,integer,numeric,integer,numeric,numeric,numeric,integer,text,text,text,text)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
      AND position('public.assert_patient_facility_context(_patient_id)' IN pg_catalog.pg_get_functiondef(p.oid))>0
      AND position('patient_id, facility_id, recorded_by' IN pg_catalog.pg_get_functiondef(p.oid))>0
  ),
  'online triage RPC persists the asserted patient facility'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.record_triage_assessment_offline(uuid,uuid,integer,integer,integer,numeric,integer,numeric,numeric,numeric,integer,text,text,text,text)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
      AND position('public.assert_patient_facility_context(_patient_id)' IN pg_catalog.pg_get_functiondef(p.oid))>0
      AND position('ON CONFLICT(id) DO NOTHING' IN pg_catalog.pg_get_functiondef(p.oid))>0
  ),
  'offline triage replay is facility-bound and race-safe'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.triage_assessments'::regclass
      AND conname='triage_assessments_requires_measured_vital'
  ),
  'triage database constraint requires at least one measured vital'
);

SELECT * FROM finish();
ROLLBACK;
