BEGIN;
SELECT plan(17);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'emergency creation remains SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.create_emergency_case(uuid,text,text,text,uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_emergency_case(uuid,text,text,text,uuid)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure
      AND a.grantee=0 AND a.privilege_type='EXECUTE'
  ),
  'only authenticated users can execute emergency creation'
);
SELECT ok(
  position('assert_patient_facility_context' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0
  AND position('facility_id' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0,
  'emergency creation asserts patient facility context and persists facility attribution'
);
SELECT ok(
  position('triage_priority' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0
  AND position('WHEN ''resuscitation'' THEN ''critical''' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0,
  'emergency creation preserves canonical triage-priority mapping'
);
SELECT ok(
  position('public.has_role(uid,''it_admin'')' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0
  AND position('public.has_role(uid,''midwife'')' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0
  AND position('public.has_role(uid,''front_desk'')' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0,
  'emergency creation preserves its canonical operational role set'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'theatre creation remains SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure
      AND a.grantee=0 AND a.privilege_type='EXECUTE'
  ),
  'only authenticated users can execute theatre creation'
);
SELECT ok(
  position('assert_patient_facility_context' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0
  AND position('facility_id' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0,
  'theatre creation asserts patient facility context and persists facility attribution'
);
SELECT ok(
  position('WHERE id=_encounter_id AND facility_id=pf' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0,
  'theatre creation links only encounters in the patient facility'
);
SELECT ok(
  position('Assigned surgeon must be a practitioner' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0
  AND position('Assigned anesthetist must be a practitioner' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0,
  'theatre creation retains surgeon and anesthetist role validation'
);
SELECT ok(
  position('scheduled_start' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0
  AND position('theatre_name' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0
  AND position('''requested''' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0,
  'theatre creation retains canonical scheduling fields and requested state'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'transfusion creation remains SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.create_transfusion_record(uuid,text,text,text,boolean,uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_transfusion_record(uuid,text,text,text,boolean,uuid)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure
      AND a.grantee=0 AND a.privilege_type='EXECUTE'
  ),
  'only authenticated users can execute transfusion creation'
);
SELECT ok(
  position('assert_patient_facility_context' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0
  AND position('facility_id' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0,
  'transfusion creation asserts patient facility context and persists facility attribution'
);
SELECT ok(
  position('WHERE id=_encounter_id AND facility_id=pf FOR UPDATE' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0,
  'transfusion creation locks only encounters in the patient facility'
);
SELECT ok(
  position('unit identifier are required' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0
  AND position('Blood unit is already assigned to an active transfusion record' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0,
  'transfusion creation requires a unit identifier and protects against duplicate active unit assignment'
);
SELECT ok(
  position('_consent_confirmed IS NOT TRUE' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0
  AND position('public.has_role(uid,''specialist_nurse'')' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0,
  'transfusion creation preserves documented consent and specialist-nurse authorization'
);

SELECT * FROM finish();
ROLLBACK;
