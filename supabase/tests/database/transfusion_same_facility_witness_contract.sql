BEGIN;

SELECT plan(11);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.verify_transfusion_record(uuid,uuid)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'transfusion verification remains SECURITY DEFINER with an empty search_path'
);

SELECT ok(
  has_function_privilege('authenticated', 'public.verify_transfusion_record(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.verify_transfusion_record(uuid,uuid)', 'EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl, acldefault('f', p.proowner))) a
    WHERE p.oid = 'public.verify_transfusion_record(uuid,uuid)'::regprocedure
      AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
  ),
  'only authenticated users can execute the verification RPC'
);

SELECT ok(
  position('facility_memberships' IN pg_get_functiondef('public.verify_transfusion_record(uuid,uuid)'::regprocedure)) > 0
  AND position('is_active' IN pg_get_functiondef('public.verify_transfusion_record(uuid,uuid)'::regprocedure)) > 0,
  'verification enforces active facility membership for the verifier and witness'
);

SELECT ok(
  position('fm.facility_id = v_facility' IN pg_get_functiondef('public.verify_transfusion_record(uuid,uuid)'::regprocedure)) > 0
  AND position('ur.role IN' IN pg_get_functiondef('public.verify_transfusion_record(uuid,uuid)'::regprocedure)) > 0,
  'witness role and facility must match the transfusion patient facility'
);

SELECT ok(
  position('_witnessed_by = v_user' IN pg_get_functiondef('public.verify_transfusion_record(uuid,uuid)'::regprocedure)) > 0
  AND position('Only an issued transfusion can be independently verified' IN pg_get_functiondef('public.verify_transfusion_record(uuid,uuid)'::regprocedure)) > 0,
  'self-witnessing remains prohibited and only issued records can be verified'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.get_transfusion_verification_context(uuid)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'witness context is exposed only through a SECURITY DEFINER RPC with an empty search_path'
);

SELECT ok(
  has_function_privilege('authenticated', 'public.get_transfusion_verification_context(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.get_transfusion_verification_context(uuid)', 'EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl, acldefault('f', p.proowner))) a
    WHERE p.oid = 'public.get_transfusion_verification_context(uuid)'::regprocedure
      AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
  ),
  'only authenticated users can execute the facility-scoped witness context RPC'
);

SELECT ok(
  position('facility_memberships' IN pg_get_functiondef('public.get_transfusion_verification_context(uuid)'::regprocedure)) > 0
  AND position('fm.facility_id = v_facility' IN pg_get_functiondef('public.get_transfusion_verification_context(uuid)'::regprocedure)) > 0
  AND position('p.id <> v_user' IN pg_get_functiondef('public.get_transfusion_verification_context(uuid)'::regprocedure)) > 0,
  'witness directory is limited to active same-facility clinical users other than the verifier'
);


SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.guard_transfusion_record_integrity()'::regprocedure
      AND p.prosecdef IS FALSE
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  )
  AND position('NEW.administered_by' IN pg_get_functiondef('public.guard_transfusion_record_integrity()'::regprocedure)) > 0
  AND position('facility_memberships' IN pg_get_functiondef('public.guard_transfusion_record_integrity()'::regprocedure)) > 0,
  'active transfusion lifecycle rechecks same-facility witness membership and prohibits the administering staff member from witnessing'
);


SELECT ok(
  position('Independent verification has already been recorded and cannot be overwritten' IN pg_get_functiondef('public.verify_transfusion_record(uuid,uuid)'::regprocedure)) > 0,
  'an existing independent verification cannot be silently replaced while the record remains issued'
);


SELECT ok(
  NOT has_function_privilege('authenticated', 'public.guard_transfusion_record_integrity()', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.guard_transfusion_record_integrity()', 'EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl, acldefault('f', p.proowner))) a
    WHERE p.oid = 'public.guard_transfusion_record_integrity()'::regprocedure
      AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
  ),
  'the internal transfusion trigger function is not client-callable by authenticated, anon or PUBLIC'
);

SELECT * FROM finish();
ROLLBACK;
