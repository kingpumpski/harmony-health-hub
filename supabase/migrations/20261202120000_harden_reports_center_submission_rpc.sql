-- Harden the Reports Center submission transition RPC without changing its contract.
-- All referenced relations and helpers are schema-qualified; an empty search_path
-- prevents caller-controlled object shadowing inside this SECURITY DEFINER function.
BEGIN;

CREATE OR REPLACE FUNCTION public.mark_report_submissions_submitted(_submission_ids UUID[])
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_updated integer := 0;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication is required.' USING errcode = '42501';
  END IF;

  IF NOT (
    public.has_role(v_user, 'admin')
    OR public.has_role(v_user, 'practitioner')
    OR public.has_role(v_user, 'nurse')
    OR public.has_role(v_user, 'midwife')
    OR public.has_role(v_user, 'specialist_nurse')
  ) THEN
    RAISE EXCEPTION 'You are not authorized to submit reports.' USING errcode = '42501';
  END IF;

  UPDATE public.report_submissions AS rs
  SET
    status = 'submitted',
    submitted_at = pg_catalog.now(),
    submitted_by = v_user,
    updated_at = pg_catalog.now()
  WHERE rs.id = ANY(COALESCE(_submission_ids, '{}'::uuid[]))
    AND rs.status IN ('pending', 'overdue')
    AND public.has_facility_access(v_user, rs.facility_id);

  GET DIAGNOSTICS v_updated = ROW_COUNT;
  RETURN v_updated;
END;
$function$;

REVOKE ALL ON FUNCTION public.mark_report_submissions_submitted(UUID[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mark_report_submissions_submitted(UUID[]) TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
