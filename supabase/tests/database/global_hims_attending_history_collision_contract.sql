BEGIN;
SELECT plan(10);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.maternity_episodes'::regclass)
  AND (SELECT relrowsecurity FROM pg_class WHERE oid='public.maternity_observations'::regclass),
  'maternity episode and observation tables retain row-level security'
);
SELECT ok(
  has_table_privilege('authenticated','public.maternity_episodes','SELECT')
  AND has_table_privilege('authenticated','public.maternity_observations','SELECT'),
  'authenticated clinical users retain maternity reads'
);
SELECT ok(
  NOT has_table_privilege('authenticated','public.maternity_episodes','INSERT')
  AND NOT has_table_privilege('authenticated','public.maternity_episodes','UPDATE')
  AND NOT has_table_privilege('authenticated','public.maternity_episodes','DELETE')
  AND NOT has_table_privilege('authenticated','public.maternity_observations','INSERT')
  AND NOT has_table_privilege('authenticated','public.maternity_observations','UPDATE')
  AND NOT has_table_privilege('authenticated','public.maternity_observations','DELETE'),
  'maternity mutations remain behind workflow RPCs'
);
SELECT ok(
  NOT has_table_privilege('anon','public.maternity_episodes','INSERT')
  AND NOT has_table_privilege('anon','public.maternity_observations','INSERT'),
  'anonymous users cannot create maternity records'
);

SELECT ok(
  NOT has_table_privilege('authenticated','public.system_audit_log','INSERT')
  AND NOT has_table_privilege('authenticated','public.system_audit_log','UPDATE')
  AND NOT has_table_privilege('authenticated','public.system_audit_log','DELETE'),
  'authenticated users cannot directly mutate the system audit log'
);
SELECT ok(
  NOT has_table_privilege('authenticated','public.facility_configuration','INSERT')
  AND NOT has_table_privilege('authenticated','public.facility_configuration','UPDATE')
  AND NOT has_table_privilege('authenticated','public.facility_configuration','DELETE')
  AND has_table_privilege('authenticated','public.facility_configuration','SELECT'),
  'facility configuration remains readable but writable only through its workflow RPC'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.get_attending_patient_history(uuid,uuid)'::regprocedure
      AND p.prosecdef
      AND p.provolatile='s'
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'attending patient history is a stable SECURITY DEFINER read with empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.get_attending_patient_history(uuid,uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.get_attending_patient_history(uuid,uuid)','EXECUTE'),
  'attending patient history is callable by authenticated users, not anon'
);
SELECT ok(
  position('assert_patient_facility_read_context' IN pg_catalog.pg_get_functiondef('public.get_attending_patient_history(uuid,uuid)'::regprocedure))>0,
  'attending history uses the non-mutating facility read assertion'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.get_maternity_workspace(integer,uuid)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'maternity workspace remains SECURITY DEFINER with empty search_path'
);
SELECT ok(
  position('p.facility_id = me.facility_id' IN pg_catalog.pg_get_functiondef('public.get_maternity_workspace(integer,uuid)'::regprocedure))>0
  AND position('me.facility_id = v_facility' IN pg_catalog.pg_get_functiondef('public.get_maternity_workspace(integer,uuid)'::regprocedure))>0,
  'maternity workspace enforces patient/episode lineage and active facility scope'
);

SELECT * FROM finish();
ROLLBACK;
