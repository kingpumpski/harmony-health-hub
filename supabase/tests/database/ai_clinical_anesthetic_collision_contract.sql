BEGIN;
SELECT plan(10);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.anesthetic_assessments'::regclass),
  'anesthetic assessments retain row-level security'
);
SELECT ok(
  has_table_privilege('authenticated','public.anesthetic_assessments','SELECT'),
  'authenticated users retain anesthetic assessment reads'
);
SELECT ok(
  NOT has_table_privilege('authenticated','public.anesthetic_assessments','INSERT')
  AND NOT has_table_privilege('authenticated','public.anesthetic_assessments','UPDATE')
  AND NOT has_table_privilege('authenticated','public.anesthetic_assessments','DELETE'),
  'authenticated users cannot directly mutate anesthetic assessments'
);
SELECT ok(
  NOT has_table_privilege('anon','public.anesthetic_assessments','INSERT')
  AND NOT has_table_privilege('anon','public.anesthetic_assessments','UPDATE')
  AND NOT has_table_privilege('anon','public.anesthetic_assessments','DELETE'),
  'anonymous users cannot mutate anesthetic assessments'
);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.ai_clinical_sessions'::regclass),
  'AI clinical sessions retain row-level security'
);
SELECT ok(
  has_table_privilege('authenticated','public.ai_clinical_sessions','SELECT'),
  'authenticated users retain AI session reads'
);
SELECT ok(
  NOT has_table_privilege('authenticated','public.ai_clinical_sessions','INSERT')
  AND NOT has_table_privilege('authenticated','public.ai_clinical_sessions','UPDATE')
  AND NOT has_table_privilege('authenticated','public.ai_clinical_sessions','DELETE'),
  'authenticated users cannot bypass the AI session RPC write workflow'
);
SELECT ok(
  NOT has_table_privilege('anon','public.ai_clinical_sessions','INSERT')
  AND NOT has_table_privilege('anon','public.ai_clinical_sessions','UPDATE')
  AND NOT has_table_privilege('anon','public.ai_clinical_sessions','DELETE'),
  'anonymous users cannot mutate AI clinical sessions'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid='public.create_ai_clinical_session(uuid,text,jsonb,jsonb)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ),
  'AI session creation RPC remains SECURITY DEFINER with an empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.create_ai_clinical_session(uuid,text,jsonb,jsonb)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_ai_clinical_session(uuid,text,jsonb,jsonb)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.create_ai_clinical_session(uuid,text,jsonb,jsonb)'::regprocedure
      AND a.grantee=0 AND a.privilege_type='EXECUTE'
  ),
  'AI session creation is executable by authenticated users only'
);

SELECT * FROM finish();
ROLLBACK;
