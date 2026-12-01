BEGIN;
SELECT plan(17);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_proc p WHERE p.oid='public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure
    AND p.prosecdef AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]),
  'emergency creation is SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.create_emergency_case(uuid,text,text,text,uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_emergency_case(uuid,text,text,text,uuid)','EXECUTE')
  AND NOT EXISTS (SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure
      AND a.grantee=0 AND a.privilege_type='EXECUTE'),
  'only authenticated users can execute emergency creation'
);
SELECT ok(
  position('assert_patient_facility_context' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0
  AND position('Patient facility attribution is unresolved' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0,
  'emergency creation requires a resolvable patient facility and active facility context'
);
SELECT ok(
  position('facility_id' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0,
  'new emergency records persist patient facility attribution'
);
SELECT ok(
  position('triage_priority' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0
  AND position('WHEN ''resuscitation'' THEN ''critical''' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0
  AND position('public.has_role(uid,''it_admin'')' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0,
  'emergency creation preserves canonical triage-priority mapping and administrator role compatibility'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_proc p WHERE p.oid='public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure
    AND p.prosecdef AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]),
  'theatre creation is SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)','EXECUTE')
  AND NOT EXISTS (SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure
      AND a.grantee=0 AND a.privilege_type='EXECUTE'),
  'only authenticated users can execute theatre creation'
);
SELECT ok(
  position('assert_patient_facility_context' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0
  AND position('Patient facility attribution is unresolved' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0,
  'theatre creation requires a resolvable patient facility and active facility context'
);
SELECT ok(
  position('Encounter facility does not match patient facility' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0
  AND position('facility_id' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0,
  'theatre creation validates encounter facility and persists patient facility'
);
SELECT ok(
  position('scheduled_start' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0
  AND position('theatre_name' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0
  AND position('Assigned surgeon must be a practitioner' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0
  AND position('''requested''' IN pg_catalog.pg_get_functiondef('public.create_theatre_case(uuid,text,timestamp with time zone,text,text,uuid,uuid,uuid)'::regprocedure))>0,
  'theatre creation preserves canonical scheduling columns, surgeon validation and requested state'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_proc p WHERE p.oid='public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure
    AND p.prosecdef AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]),
  'transfusion creation is SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.create_transfusion_record(uuid,text,text,text,boolean,uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_transfusion_record(uuid,text,text,text,boolean,uuid)','EXECUTE')
  AND NOT EXISTS (SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure
      AND a.grantee=0 AND a.privilege_type='EXECUTE'),
  'only authenticated users can execute transfusion creation'
);
SELECT ok(
  position('assert_patient_facility_context' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0
  AND position('Patient facility attribution is unresolved' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0,
  'transfusion creation requires a resolvable patient facility and active facility context'
);
SELECT ok(
  position('Encounter facility does not match patient facility' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0
  AND position('facility_id' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0,
  'transfusion creation validates encounter facility and persists patient facility'
);
SELECT ok(
  position('unit identifier are required' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0
  AND position('Blood unit is already assigned to an active transfusion record' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0
  AND position('unit_identifier' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0,
  'transfusion creation preserves required unit identification and duplicate active-unit protection'
);
SELECT ok(
  position('_consent_confirmed IS NOT TRUE' IN pg_catalog.pg_get_functiondef('public.create_transfusion_record(uuid,text,text,text,boolean,uuid)'::regprocedure))>0,
  'transfusion creation continues to require documented consent'
);
SELECT ok(
  position('Only an administrator may assign another officer during creation' IN pg_catalog.pg_get_functiondef('public.create_emergency_case(uuid,text,text,text,uuid)'::regprocedure))>0,
  'emergency creation retains its existing officer-assignment authorization'
);

SELECT * FROM finish();
ROLLBACK;
