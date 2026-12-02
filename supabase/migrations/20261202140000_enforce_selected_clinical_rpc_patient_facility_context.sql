-- Require explicit active patient-facility context for staff-initiated
-- AI report requests, telemedicine scheduling and fertility-cycle transitions.
-- Patient-owned AI report self-service remains available without staff context.
-- The shared helper preserves TEST-0001 isolation and admin/IT-admin rules.
BEGIN;

CREATE OR REPLACE FUNCTION public.create_ai_report_request(
  _patient_id uuid,
  _report_type text DEFAULT 'medical_summary'::text
)
RETURNS public.ai_report_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_report public.ai_report_requests;
  v_type text := lower(pg_catalog.btrim(coalesce(_report_type, 'medical_summary')));
  v_email text := lower(nullif(trim(auth.jwt()->>'email'), ''));
  v_owned boolean;
  v_staff boolean;
BEGIN
  IF uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF _patient_id IS NULL THEN
    RAISE EXCEPTION 'Patient is required';
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.patients p
    WHERE p.id = _patient_id
      AND coalesce(p.status, 'active') <> 'inactive'
      AND (
        p.user_id = uid
        OR (
          p.user_id IS NULL
          AND v_email IS NOT NULL
          AND lower(p.email) = v_email
        )
      )
  ) INTO v_owned;

  v_staff :=
    public.has_role(uid, 'admin')
    OR public.has_role(uid, 'it_admin')
    OR public.has_role(uid, 'practitioner')
    OR public.has_role(uid, 'nurse')
    OR public.has_role(uid, 'midwife')
    OR public.has_role(uid, 'specialist_nurse')
    OR public.has_role(uid, 'radiologist');

  IF NOT (
    v_owned
    OR v_staff
  ) THEN
    RAISE EXCEPTION 'Not authorised to request this patient report';
  END IF;

  IF v_type <> 'medical_summary' THEN
    RAISE EXCEPTION 'Unsupported report type';
  END IF;

  -- Patient self-service retains its ownership check. Staff access, including
  -- staff who also own a patient portal account, must pass facility context.
  IF v_staff THEN
    PERFORM public.assert_patient_facility_context(_patient_id);
  END IF;

  INSERT INTO public.ai_report_requests(
    patient_id,
    requested_by,
    report_type,
    status
  )
  VALUES (_patient_id, uid, v_type, 'processing')
  RETURNING * INTO v_report;

  RETURN v_report;
END;
$function$;

CREATE OR REPLACE FUNCTION public.schedule_video_session(
  _patient_id uuid,
  _scheduled_at timestamp with time zone,
  _provider text DEFAULT 'jitsi'::text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_id uuid;
  v_room text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT (
    public.has_role(auth.uid(), 'admin')
    OR public.has_role(auth.uid(), 'practitioner')
  ) THEN
    RAISE EXCEPTION 'Telemedicine scheduling requires a practitioner role';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.patients
    WHERE id = _patient_id
  ) THEN
    RAISE EXCEPTION 'Patient not found';
  END IF;

  -- Fail closed when a practitioner has no active facility or selects a
  -- patient belonging to another facility. Admin/test behavior stays centralized.
  PERFORM public.assert_patient_facility_context(_patient_id);

  IF _scheduled_at IS NULL OR _scheduled_at < now() - interval '5 minutes' THEN
    RAISE EXCEPTION 'A valid future appointment time is required';
  END IF;

  v_room := 'harmony-' || replace(gen_random_uuid()::text, '-', '');

  INSERT INTO public.video_sessions(
    patient_id,
    practitioner_id,
    room_name,
    provider,
    scheduled_at,
    status,
    payment_required,
    payment_received
  )
  VALUES (
    _patient_id,
    auth.uid(),
    v_room,
    COALESCE(NULLIF(trim(_provider), ''), 'jitsi'),
    _scheduled_at,
    'scheduled',
    true,
    false
  )
  RETURNING id INTO v_id;

  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.transition_fertility_cycle_workflow(
  _cycle_id uuid,
  _status text,
  _outcome text DEFAULT NULL::text
)
RETURNS public.fertility_cycles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_cycle public.fertility_cycles;
  v_patient uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT (
    public.has_role(auth.uid(), 'admin')
    OR public.has_role(auth.uid(), 'practitioner')
    OR public.has_role(auth.uid(), 'nurse')
    OR public.has_role(auth.uid(), 'midwife')
  ) THEN
    RAISE EXCEPTION 'Insufficient role for fertility workflow';
  END IF;

  IF lower(trim(_status)) NOT IN (
    'active',
    'completed',
    'cancelled',
    'successful',
    'unsuccessful'
  ) THEN
    RAISE EXCEPTION 'Unsupported fertility cycle status';
  END IF;

  -- Lock and resolve the cycle's patient before any workflow update.
  SELECT patient_id
    INTO v_patient
  FROM public.fertility_cycles
  WHERE id = _cycle_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Fertility cycle not found';
  END IF;

  PERFORM public.assert_patient_facility_context(v_patient);

  UPDATE public.fertility_cycles
  SET status = lower(trim(_status)),
      outcome = NULLIF(trim(_outcome), ''),
      updated_at = now()
  WHERE id = _cycle_id
  RETURNING * INTO v_cycle;

  PERFORM public.record_system_audit(
    'fertility_cycle_transitioned',
    'fertility',
    'fertility_cycle',
    v_cycle.id,
    'info',
    jsonb_build_object('status', v_cycle.status, 'outcome', v_cycle.outcome)
  );

  RETURN v_cycle;
END;
$function$;

-- Preserve the observed authenticated/service-role execution contract.
REVOKE ALL ON FUNCTION public.create_ai_report_request(uuid, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_ai_report_request(uuid, text)
  TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.schedule_video_session(uuid, timestamptz, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.schedule_video_session(uuid, timestamptz, text)
  TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.transition_fertility_cycle_workflow(uuid, text, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.transition_fertility_cycle_workflow(uuid, text, text)
  TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;
