BEGIN;

SELECT plan(9);

SELECT ok(
  to_regprocedure('public.get_pharmacy_workspace(integer)') IS NOT NULL,
  'the pharmacy workspace RPC signature remains available'
);

SELECT ok(
  NOT has_function_privilege('anon','public.get_pharmacy_workspace(integer)','EXECUTE'),
  'anonymous callers cannot execute the pharmacy workspace RPC'
);

SELECT ok(
  has_function_privilege('authenticated','public.get_pharmacy_workspace(integer)','EXECUTE'),
  'authenticated pharmacy users retain workspace RPC execution'
);

SELECT ok(
  has_function_privilege('service_role','public.get_pharmacy_workspace(integer)','EXECUTE'),
  'service-role execution remains available'
);

SELECT ok(
  (SELECT coalesce(proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']
   FROM pg_proc WHERE oid = 'public.get_pharmacy_workspace(integer)'::regprocedure),
  'the SECURITY DEFINER RPC pins an empty search_path'
);

SELECT ok(
  position('hms_current_user_is_test_user' IN pg_get_functiondef('public.get_pharmacy_workspace(integer)'::regprocedure)) > 0,
  'the workspace evaluates designated test-user status'
);

SELECT ok(
  position('hms_test_facility_id' IN pg_get_functiondef('public.get_pharmacy_workspace(integer)'::regprocedure)) > 0
  AND position('v_test_facility IS NULL' IN pg_get_functiondef('public.get_pharmacy_workspace(integer)'::regprocedure)) > 0,
  'test-user facility resolution fails closed when TEST-0001 is unavailable'
);

SELECT ok(
  position('NOT v_test_user' IN pg_get_functiondef('public.get_pharmacy_workspace(integer)'::regprocedure)) > 0
  AND position('p.facility_id = v_facility' IN pg_get_functiondef('public.get_pharmacy_workspace(integer)'::regprocedure)) > 0
  AND position('d.facility_id = v_facility' IN pg_get_functiondef('public.get_pharmacy_workspace(integer)'::regprocedure)) > 0,
  'admin test-user patient, prescription and dispensing-plan reads are facility-scoped'
);

SELECT ok(
  position('AND NOT v_test_user THEN' IN pg_get_functiondef('public.get_pharmacy_workspace(integer)'::regprocedure)) > 0
  AND position('s.facility_id = v_facility' IN pg_get_functiondef('public.get_pharmacy_workspace(integer)'::regprocedure)) > 0,
  'unassigned stock is hidden from test users and POS sales remain facility-scoped'
);

SELECT * FROM finish();
ROLLBACK;
