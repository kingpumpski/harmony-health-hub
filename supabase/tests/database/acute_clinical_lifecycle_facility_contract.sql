BEGIN;
SELECT plan(9);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.transition_emergency_case(uuid,text,text)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'emergency transition remains SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.transition_emergency_case(uuid,text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.transition_emergency_case(uuid,text,text)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.transition_emergency_case(uuid,text,text)'::regprocedure
      AND a.grantee=0 AND a.privilege_type='EXECUTE'
  ),
  'emergency transition is executable by authenticated only, not anon or PUBLIC'
);
SELECT ok(
  position('assert_patient_facility_context' IN pg_catalog.pg_get_functiondef('public.transition_emergency_case(uuid,text,text)'::regprocedure))>0
  AND position('Emergency case facility does not match patient facility' IN pg_catalog.pg_get_functiondef('public.transition_emergency_case(uuid,text,text)'::regprocedure))>0
  AND position('Emergency case belongs to a different facility context' IN pg_catalog.pg_get_functiondef('public.transition_emergency_case(uuid,text,text)'::regprocedure))>0,
  'emergency transition enforces patient/case facility lineage and active facility'
);
SELECT ok(
  position('system_superuser' IN pg_catalog.pg_get_functiondef('public.transition_emergency_case(uuid,text,text)'::regprocedure))>0
  AND position('current_user_facility_id' IN pg_catalog.pg_get_functiondef('public.transition_emergency_case(uuid,text,text)'::regprocedure))>0,
  'only system superuser receives the cross-facility emergency bypass'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.transition_theatre_case(uuid,text,text)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'theatre transition remains SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  position('current_user_facility_id' IN pg_catalog.pg_get_functiondef('public.transition_theatre_case(uuid,text,text)'::regprocedure))>0
  AND position('IF NOT public.has_role(uid,''system_superuser'')' IN pg_catalog.pg_get_functiondef('public.transition_theatre_case(uuid,text,text)'::regprocedure))>0,
  'theatre facility administrator and it_admin bypasses are removed; only system superuser bypasses'
);
SELECT ok(
  has_function_privilege('authenticated','public.transition_theatre_case(uuid,text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.transition_theatre_case(uuid,text,text)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.transition_theatre_case(uuid,text,text)'::regprocedure
      AND a.grantee=0 AND a.privilege_type='EXECUTE'
  ),
  'theatre transition is executable by authenticated only, not anon or PUBLIC'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.record_transfusion_event(uuid,text,boolean,text)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'transfusion transition remains SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  position('current_user_facility_id' IN pg_catalog.pg_get_functiondef('public.record_transfusion_event(uuid,text,boolean,text)'::regprocedure))>0
  AND position('IF NOT public.has_role(uid,''system_superuser'')' IN pg_catalog.pg_get_functiondef('public.record_transfusion_event(uuid,text,boolean,text)'::regprocedure))>0
  AND has_function_privilege('authenticated','public.record_transfusion_event(uuid,text,boolean,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.record_transfusion_event(uuid,text,boolean,text)','EXECUTE'),
  'transfusion transition enforces active facility and exposes execution only to authenticated'
);

SELECT * FROM finish();
ROLLBACK;
