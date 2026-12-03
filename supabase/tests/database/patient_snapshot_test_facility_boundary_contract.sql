BEGIN;

SELECT plan(7);

SELECT ok(
  pg_get_function_identity_arguments('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure) = '_patient_id uuid',
  'clinical snapshot RPC retains its public signature'
);

SELECT ok(
  position('public.hms_current_user_is_test_user()' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure)) > 0
  AND position('public.hms_test_facility_id()' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure)) > 0,
  'test-user facility isolation is explicitly enforced'
);

SELECT ok(
  position('public.hms_current_user_is_test_user()' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure))
  < position('is_patient :=' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure)),
  'test-user boundary is evaluated before patient and staff role branches'
);

SELECT ok(
  position('public.assert_patient_facility_read_context(_patient_id)' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure)) > 0
  AND position('public.assert_patient_facility_read_context(_patient_id)' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure))
      < position('RETURN jsonb_build_object' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure)),
  'non-patient callers use shared facility-read policy before clinical data is returned'
);

SELECT ok(
  position('v_owned_patient IS NULL' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure)) > 0,
  'patient self-service ownership check remains present'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
      AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
      AND has_function_privilege('service_role', p.oid, 'EXECUTE')
      AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
  ),
  'RPC remains SECURITY DEFINER, empty-search-path pinned and restricted to authenticated/service_role'
);

SELECT ok(
  position('r.status=''approved''' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure)) > 0
  AND position('o.status=''approved''' IN pg_get_functiondef('public.get_patient_hub_clinical_snapshot(uuid)'::regprocedure)) > 0,
  'approved-only laboratory result filtering is retained'
);

SELECT * FROM finish();
ROLLBACK;
