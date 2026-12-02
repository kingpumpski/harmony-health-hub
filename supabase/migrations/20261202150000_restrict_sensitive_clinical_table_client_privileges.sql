-- Remove unnecessary direct client table privileges from sensitive clinical
-- workflow records. Authenticated clients retain RLS-governed SELECT only;
-- privileged server workflows continue to use service_role.
BEGIN;

REVOKE ALL ON TABLE
  public.ai_report_requests,
  public.fertility_cycles,
  public.video_sessions
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE
  public.ai_report_requests,
  public.fertility_cycles,
  public.video_sessions
TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
