BEGIN;

SELECT plan(6);

SELECT ok(
  pg_get_function_identity_arguments('public.get_patient_directory(text,integer)'::regprocedure) = '_query text, _limit integer',
  'patient directory RPC signature is unchanged'
);

SELECT ok(
  position('public.hms_current_user_is_test_user()' IN pg_get_functiondef('public.get_patient_directory(text,integer)'::regprocedure)) > 0
  AND position('public.hms_test_facility_id()' IN pg_get_functiondef('public.get_patient_directory(text,integer)'::regprocedure)) > 0,
  'patient directory resolves test-user status and TEST-0001 facility'
);

SELECT ok(
  position('IF is_test_user THEN' IN pg_get_functiondef('public.get_patient_directory(text,integer)'::regprocedure))
  < position('is_platform_admin :=' IN pg_get_functiondef('public.get_patient_directory(text,integer)'::regprocedure)),
  'test-facility assignment occurs before platform administrator bypass logic'
);

SELECT ok(
  position('active_facility := test_facility' IN pg_get_functiondef('public.get_patient_directory(text,integer)'::regprocedure)) > 0
  AND position('p.facility_id = active_facility' IN pg_get_functiondef('public.get_patient_directory(text,integer)'::regprocedure)) > 0,
  'test users are scoped to TEST-0001 by the directory query'
);

SELECT ok(
  position('CASE WHEN can_sensitive THEN p.ghana_card_number ELSE NULL END' IN pg_get_functiondef('public.get_patient_directory(text,integer)'::regprocedure)) > 0
  AND position('CASE WHEN can_sensitive THEN p.insurance_number ELSE NULL END' IN pg_get_functiondef('public.get_patient_directory(text,integer)'::regprocedure)) > 0,
  'existing role-based sensitive-field filtering remains present'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.get_patient_directory(text,integer)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
      AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
      AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
  ),
  'patient directory remains SECURITY DEFINER with empty search_path and authenticated-only execution'
);

SELECT * FROM finish();
ROLLBACK;
