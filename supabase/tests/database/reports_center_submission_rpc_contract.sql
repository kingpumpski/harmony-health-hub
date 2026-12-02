BEGIN;

SELECT plan(6);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'mark_report_submissions_submitted'
      AND pg_catalog.pg_get_function_identity_arguments(p.oid) = '_submission_ids uuid[]'
      AND p.prosecdef
  ),
  'submission transition remains SECURITY DEFINER'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'mark_report_submissions_submitted'
      AND 'search_path=""' = ANY(p.proconfig)
  ),
  'submission transition has an empty search_path'
);

SELECT ok(
  has_function_privilege('authenticated', 'public.mark_report_submissions_submitted(uuid[])', 'EXECUTE'),
  'authenticated users retain the governed submission RPC'
);

SELECT ok(
  NOT has_function_privilege('anon', 'public.mark_report_submissions_submitted(uuid[])', 'EXECUTE'),
  'anonymous users cannot execute the submission RPC'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl, acldefault('f', p.proowner))) a
    WHERE n.nspname = 'public'
      AND p.proname = 'mark_report_submissions_submitted'
      AND a.grantee = 0
      AND a.privilege_type = 'EXECUTE'
  ),
  'PUBLIC has no direct execute grant'
);

SELECT ok(
  has_table_privilege('authenticated', 'public.report_submissions', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.report_submissions', 'UPDATE'),
  'the RPC retains read access while direct authenticated updates remain revoked'
);

SELECT * FROM finish();
ROLLBACK;
