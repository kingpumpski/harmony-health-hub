BEGIN;

SELECT plan(12);

SELECT ok(
  'public.create_ai_report_request(uuid,text)'::regprocedure IS NOT NULL,
  'AI report request RPC signature remains available'
);

SELECT ok(
  position(
    'public.assert_patient_facility_context(_patient_id)'
    IN pg_get_functiondef('public.create_ai_report_request(uuid,text)'::regprocedure)
  ) > 0
  AND position(
    'public.assert_patient_facility_context(_patient_id)'
    IN pg_get_functiondef('public.create_ai_report_request(uuid,text)'::regprocedure)
  ) < position(
    'insert into public.ai_report_requests'
    IN lower(pg_get_functiondef('public.create_ai_report_request(uuid,text)'::regprocedure))
  ),
  'staff facility assertion occurs before AI report request insertion'
);

SELECT ok(
  position('v_owned' IN pg_get_functiondef('public.create_ai_report_request(uuid,text)'::regprocedure)) > 0
  AND position('p.user_id = uid' IN lower(pg_get_functiondef('public.create_ai_report_request(uuid,text)'::regprocedure))) > 0
  AND position('v_staff' IN pg_get_functiondef('public.create_ai_report_request(uuid,text)'::regprocedure)) > 0,
  'patient-owned self-service and separate staff authorization branches remain present'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.create_ai_report_request(uuid,text)'::regprocedure
      AND p.prosecdef
      AND p.proconfig @> ARRAY['search_path=pg_catalog, public']::text[]
      AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
      AND has_function_privilege('service_role', p.oid, 'EXECUTE')
      AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
  ),
  'AI report RPC retains SECURITY DEFINER, pinned search_path and intended grants'
);

SELECT ok(
  'public.schedule_video_session(uuid,timestamptz,text)'::regprocedure IS NOT NULL,
  'video scheduling RPC signature remains available'
);

SELECT ok(
  position(
    'public.assert_patient_facility_context(_patient_id)'
    IN pg_get_functiondef('public.schedule_video_session(uuid,timestamptz,text)'::regprocedure)
  ) > 0
  AND position(
    'public.assert_patient_facility_context(_patient_id)'
    IN pg_get_functiondef('public.schedule_video_session(uuid,timestamptz,text)'::regprocedure)
  ) < position(
    'insert into public.video_sessions'
    IN lower(pg_get_functiondef('public.schedule_video_session(uuid,timestamptz,text)'::regprocedure))
  ),
  'video scheduling asserts patient facility context before session creation'
);

SELECT ok(
  position('telemedicine scheduling requires a practitioner role' IN lower(pg_get_functiondef('public.schedule_video_session(uuid,timestamptz,text)'::regprocedure))) > 0,
  'video scheduling practitioner/admin role gate is retained'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.schedule_video_session(uuid,timestamptz,text)'::regprocedure
      AND p.prosecdef
      AND p.proconfig @> ARRAY['search_path=pg_catalog, public']::text[]
      AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
      AND has_function_privilege('service_role', p.oid, 'EXECUTE')
      AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
  ),
  'video scheduling retains SECURITY DEFINER, pinned search_path and intended grants'
);

SELECT ok(
  'public.transition_fertility_cycle_workflow(uuid,text,text)'::regprocedure IS NOT NULL,
  'fertility transition RPC signature remains available'
);

SELECT ok(
  position('for update' IN lower(pg_get_functiondef('public.transition_fertility_cycle_workflow(uuid,text,text)'::regprocedure))) > 0
  AND position(
    'public.assert_patient_facility_context(v_patient)'
    IN pg_get_functiondef('public.transition_fertility_cycle_workflow(uuid,text,text)'::regprocedure)
  ) > 0
  AND position(
    'public.assert_patient_facility_context(v_patient)'
    IN pg_get_functiondef('public.transition_fertility_cycle_workflow(uuid,text,text)'::regprocedure)
  ) < position(
    'update public.fertility_cycles'
    IN lower(pg_get_functiondef('public.transition_fertility_cycle_workflow(uuid,text,text)'::regprocedure))
  ),
  'fertility cycle is locked and facility context is asserted before transition update'
);

SELECT ok(
  position('insufficient role for fertility workflow' IN lower(pg_get_functiondef('public.transition_fertility_cycle_workflow(uuid,text,text)'::regprocedure))) > 0,
  'existing fertility clinical role gate is retained'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = 'public.transition_fertility_cycle_workflow(uuid,text,text)'::regprocedure
      AND p.prosecdef
      AND p.proconfig @> ARRAY['search_path=pg_catalog, public']::text[]
      AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
      AND has_function_privilege('service_role', p.oid, 'EXECUTE')
      AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
  ),
  'fertility transition retains SECURITY DEFINER, pinned search_path and intended grants'
);

SELECT * FROM finish();
ROLLBACK;
