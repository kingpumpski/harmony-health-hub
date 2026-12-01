BEGIN;
SELECT plan(5);

SELECT ok(
  (SELECT pg_get_functiondef('public.get_maternity_workspace(integer,uuid)'::regprocedure)
     ILIKE '%me.facility_id IS NOT NULL%'
     AND pg_get_functiondef('public.get_maternity_workspace(integer,uuid)'::regprocedure)
     ILIKE '%p.facility_id = me.facility_id%'
     AND pg_get_functiondef('public.get_maternity_workspace(integer,uuid)'::regprocedure)
     ILIKE '%me.facility_id = v_facility%'),
  'maternity SECURITY DEFINER workspace enforces patient and active-facility lineage'
);

SELECT ok(
  (SELECT pg_get_functiondef('public.get_operational_workspace(text,integer)'::regprocedure)
     ILIKE '%s.facility_id IS NOT NULL%'
     AND pg_get_functiondef('public.get_operational_workspace(text,integer)'::regprocedure)
     ILIKE '%p.facility_id=s.facility_id%'
     AND pg_get_functiondef('public.get_operational_workspace(text,integer)'::regprocedure)
     ILIKE '%s.facility_id=v_facility%'),
  'AI operational workspace branch is constrained to the active facility'
);

SELECT ok(
  has_function_privilege('authenticated','public.get_maternity_workspace(integer,uuid)','EXECUTE')
  AND has_function_privilege('authenticated','public.get_operational_workspace(text,integer)','EXECUTE'),
  'authenticated role retains both protected workspace RPCs'
);

SELECT ok(
  NOT has_function_privilege('anon','public.get_maternity_workspace(integer,uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.get_operational_workspace(text,integer)','EXECUTE'),
  'anonymous role cannot execute either workspace RPC'
);

SELECT ok(
  NOT has_function_privilege('public','public.get_maternity_workspace(integer,uuid)','EXECUTE')
  AND NOT has_function_privilege('public','public.get_operational_workspace(text,integer)','EXECUTE'),
  'PUBLIC cannot execute either workspace RPC'
);

SELECT * FROM finish();
ROLLBACK;
