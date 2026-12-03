BEGIN;

SELECT plan(18);

SELECT ok(to_regprocedure('public.current_user_facility_id()') IS NOT NULL,
  'current-user facility resolver signature is preserved');
SELECT ok(to_regprocedure('public.has_facility_access(uuid,uuid)') IS NOT NULL,
  'user-specific facility access signature is preserved');
SELECT ok(to_regprocedure('public.current_user_has_facility_access(uuid)') IS NOT NULL,
  'current-user facility access signature is preserved');
SELECT ok(to_regprocedure('private.current_user_has_facility_data_scope(uuid,text)') IS NOT NULL,
  'private facility data-scope signature is preserved');
SELECT ok(to_regprocedure('public.set_active_facility_context(uuid)') IS NOT NULL,
  'active facility setter signature is preserved');

SELECT ok(
  position('WHEN public.hms_current_user_is_test_user() THEN public.hms_test_facility_id()'
    IN pg_get_functiondef('public.current_user_facility_id()'::regprocedure)) <
  position('WHEN public.has_role((SELECT auth.uid()), ''system_superuser'''
    IN pg_get_functiondef('public.current_user_facility_id()'::regprocedure)),
  'test-user facility resolution precedes the system-superuser branch'
);

SELECT ok(
  position('WHEN public.hms_current_user_is_test_user()' IN
    pg_get_functiondef('public.current_user_has_facility_access(uuid)'::regprocedure)) > 0
  AND position('ELSE' IN pg_get_functiondef('public.current_user_has_facility_access(uuid)'::regprocedure)) > 0
  AND position('_facility_id IS NOT NULL AND _facility_id = public.hms_test_facility_id()'
    IN pg_get_functiondef('public.current_user_has_facility_access(uuid)'::regprocedure)) > 0,
  'current-user facility access is fail-closed and test-first'
);

SELECT ok(
  position('hms_test_mode_enabled()' IN pg_get_functiondef('public.has_facility_access(uuid,uuid)'::regprocedure)) > 0
  AND position('hms_test_users' IN pg_get_functiondef('public.has_facility_access(uuid,uuid)'::regprocedure)) > 0
  AND position('THEN _facility_id IS NOT NULL AND _facility_id = public.hms_test_facility_id()'
    IN pg_get_functiondef('public.has_facility_access(uuid,uuid)'::regprocedure)) > 0,
  'user-specific access does not fall through to system-superuser grants for test identities'
);

SELECT ok(
  position('WHEN public.hms_current_user_is_test_user()' IN
    pg_get_functiondef('private.current_user_has_facility_data_scope(uuid,text)'::regprocedure)) > 0
  AND position('_target_facility_id IS NOT NULL' IN
    pg_get_functiondef('private.current_user_has_facility_data_scope(uuid,text)'::regprocedure)) > 0
  AND position('ELSE' IN
    pg_get_functiondef('private.current_user_has_facility_data_scope(uuid,text)'::regprocedure)) > 0,
  'private facility data-scope checks fail closed for test users and NULL facility IDs'
);

SELECT ok(
  position('IF v_test AND v_test_facility IS NULL THEN' IN
    pg_get_functiondef('public.set_active_facility_context(uuid)'::regprocedure)) > 0
  AND position('IF v_test AND _facility_id IS DISTINCT FROM v_test_facility THEN'
    IN pg_get_functiondef('public.set_active_facility_context(uuid)'::regprocedure)) > 0,
  'test users cannot select another facility, including system superusers'
);

SELECT ok(
  position('AND NOT public.hms_current_user_is_test_user()' IN
    pg_get_functiondef('public.get_clinician_imaging_results(integer)'::regprocedure)) > 0
  AND position('AND NOT public.hms_current_user_is_test_user()' IN
    pg_get_functiondef('public.get_clinician_lab_results(integer)'::regprocedure)) > 0,
  'clinician result reads do not use legacy NULL-facility ownership fallback in test mode'
);

SELECT ok(
  position('AND NOT public.hms_current_user_is_test_user()' IN
    pg_get_functiondef('public.acknowledge_imaging_result(uuid)'::regprocedure)) > 0
  AND position('AND NOT public.hms_current_user_is_test_user()' IN
    pg_get_functiondef('public.acknowledge_lab_result(uuid)'::regprocedure)) > 0,
  'result acknowledgements do not bypass TEST-0001 through NULL-facility ownership fallback'
);

SELECT ok(NOT has_function_privilege('anon','public.current_user_facility_id()','EXECUTE')
  AND has_function_privilege('authenticated','public.current_user_facility_id()','EXECUTE')
  AND has_function_privilege('service_role','public.current_user_facility_id()','EXECUTE'),
  'current-user facility resolver ACL is preserved');
SELECT ok(NOT has_function_privilege('anon','public.has_facility_access(uuid,uuid)','EXECUTE')
  AND NOT has_function_privilege('authenticated','public.has_facility_access(uuid,uuid)','EXECUTE')
  AND has_function_privilege('service_role','public.has_facility_access(uuid,uuid)','EXECUTE'),
  'user-specific facility helper remains service-role-only');
SELECT ok(NOT has_function_privilege('anon','public.current_user_has_facility_access(uuid)','EXECUTE')
  AND has_function_privilege('authenticated','public.current_user_has_facility_access(uuid)','EXECUTE')
  AND has_function_privilege('service_role','public.current_user_has_facility_access(uuid)','EXECUTE'),
  'current-user facility access ACL is preserved');
SELECT ok(NOT has_function_privilege('anon','private.current_user_has_facility_data_scope(uuid,text)','EXECUTE')
  AND has_function_privilege('authenticated','private.current_user_has_facility_data_scope(uuid,text)','EXECUTE')
  AND NOT has_function_privilege('service_role','private.current_user_has_facility_data_scope(uuid,text)','EXECUTE'),
  'private facility data-scope helper remains authenticated-only');
SELECT ok(NOT has_function_privilege('anon','public.set_active_facility_context(uuid)','EXECUTE')
  AND has_function_privilege('authenticated','public.set_active_facility_context(uuid)','EXECUTE')
  AND has_function_privilege('service_role','public.set_active_facility_context(uuid)','EXECUTE'),
  'active facility setter ACL is preserved');

SELECT ok(
  (SELECT coalesce(proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']
   FROM pg_proc WHERE oid='public.current_user_facility_id()'::regprocedure)
  AND (SELECT coalesce(proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']
   FROM pg_proc WHERE oid='public.set_active_facility_context(uuid)'::regprocedure)
  AND (SELECT coalesce(proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']
   FROM pg_proc WHERE oid='private.current_user_has_facility_data_scope(uuid,text)'::regprocedure),
  'critical SECURITY DEFINER helpers pin empty search_path'
);

SELECT * FROM finish();
ROLLBACK;
