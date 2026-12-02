BEGIN;

SELECT plan(8);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.ai_report_requests'::regclass)
  AND has_table_privilege('authenticated','public.ai_report_requests','SELECT')
  AND NOT has_table_privilege('anon','public.ai_report_requests','SELECT')
  AND NOT has_table_privilege('anon','public.ai_report_requests','INSERT')
  AND NOT has_table_privilege('anon','public.ai_report_requests','UPDATE')
  AND NOT has_table_privilege('anon','public.ai_report_requests','DELETE')
  AND NOT has_table_privilege('anon','public.ai_report_requests','TRUNCATE')
  AND NOT has_table_privilege('anon','public.ai_report_requests','REFERENCES')
  AND NOT has_table_privilege('anon','public.ai_report_requests','TRIGGER')
  AND NOT has_table_privilege('anon','public.ai_report_requests','MAINTAIN')
  AND NOT has_table_privilege('authenticated','public.ai_report_requests','INSERT')
  AND NOT has_table_privilege('authenticated','public.ai_report_requests','UPDATE')
  AND NOT has_table_privilege('authenticated','public.ai_report_requests','DELETE')
  AND NOT has_table_privilege('authenticated','public.ai_report_requests','TRUNCATE')
  AND NOT has_table_privilege('authenticated','public.ai_report_requests','REFERENCES')
  AND NOT has_table_privilege('authenticated','public.ai_report_requests','TRIGGER')
  AND NOT has_table_privilege('authenticated','public.ai_report_requests','MAINTAIN'),
  'AI report requests retain RLS-governed authenticated reads without excess client privileges'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='ai_report_requests'),
  'AI report request RLS policies remain installed'
);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.fertility_cycles'::regclass)
  AND has_table_privilege('authenticated','public.fertility_cycles','SELECT')
  AND NOT has_table_privilege('anon','public.fertility_cycles','SELECT')
  AND NOT has_table_privilege('anon','public.fertility_cycles','INSERT')
  AND NOT has_table_privilege('anon','public.fertility_cycles','UPDATE')
  AND NOT has_table_privilege('anon','public.fertility_cycles','DELETE')
  AND NOT has_table_privilege('anon','public.fertility_cycles','TRUNCATE')
  AND NOT has_table_privilege('anon','public.fertility_cycles','REFERENCES')
  AND NOT has_table_privilege('anon','public.fertility_cycles','TRIGGER')
  AND NOT has_table_privilege('anon','public.fertility_cycles','MAINTAIN')
  AND NOT has_table_privilege('authenticated','public.fertility_cycles','INSERT')
  AND NOT has_table_privilege('authenticated','public.fertility_cycles','UPDATE')
  AND NOT has_table_privilege('authenticated','public.fertility_cycles','DELETE')
  AND NOT has_table_privilege('authenticated','public.fertility_cycles','TRUNCATE')
  AND NOT has_table_privilege('authenticated','public.fertility_cycles','REFERENCES')
  AND NOT has_table_privilege('authenticated','public.fertility_cycles','TRIGGER')
  AND NOT has_table_privilege('authenticated','public.fertility_cycles','MAINTAIN'),
  'Fertility cycles retain RLS-governed authenticated reads without excess client privileges'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='fertility_cycles'),
  'Fertility cycle RLS policies remain installed'
);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.video_sessions'::regclass)
  AND has_table_privilege('authenticated','public.video_sessions','SELECT')
  AND NOT has_table_privilege('anon','public.video_sessions','SELECT')
  AND NOT has_table_privilege('anon','public.video_sessions','INSERT')
  AND NOT has_table_privilege('anon','public.video_sessions','UPDATE')
  AND NOT has_table_privilege('anon','public.video_sessions','DELETE')
  AND NOT has_table_privilege('anon','public.video_sessions','TRUNCATE')
  AND NOT has_table_privilege('anon','public.video_sessions','REFERENCES')
  AND NOT has_table_privilege('anon','public.video_sessions','TRIGGER')
  AND NOT has_table_privilege('anon','public.video_sessions','MAINTAIN')
  AND NOT has_table_privilege('authenticated','public.video_sessions','INSERT')
  AND NOT has_table_privilege('authenticated','public.video_sessions','UPDATE')
  AND NOT has_table_privilege('authenticated','public.video_sessions','DELETE')
  AND NOT has_table_privilege('authenticated','public.video_sessions','TRUNCATE')
  AND NOT has_table_privilege('authenticated','public.video_sessions','REFERENCES')
  AND NOT has_table_privilege('authenticated','public.video_sessions','TRIGGER')
  AND NOT has_table_privilege('authenticated','public.video_sessions','MAINTAIN'),
  'Video sessions retain RLS-governed authenticated reads without excess client privileges'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='video_sessions'),
  'Video session RLS policies remain installed'
);

SELECT ok(
  has_table_privilege('service_role','public.ai_report_requests','SELECT')
  AND has_table_privilege('service_role','public.ai_report_requests','INSERT')
  AND has_table_privilege('service_role','public.fertility_cycles','UPDATE')
  AND has_table_privilege('service_role','public.video_sessions','INSERT'),
  'service_role workflow access is preserved'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_class c
    CROSS JOIN LATERAL aclexplode(c.relacl) acl
    WHERE c.oid IN (
      'public.ai_report_requests'::regclass,
      'public.fertility_cycles'::regclass,
      'public.video_sessions'::regclass
    )
      AND acl.grantee = 0
  ),
  'PUBLIC receives no direct table privileges on the protected clinical tables'
);

SELECT * FROM finish();
ROLLBACK;
