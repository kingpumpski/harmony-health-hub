-- Preserve the legacy eight-argument appointment update RPC while applying
-- the same facility and TEST-0001 isolation boundary as the current workflow.
CREATE OR REPLACE FUNCTION public.update_appointment_workflow(
  _appointment_id uuid,
  _scheduled_at timestamptz,
  _department text,
  _reason text,
  _treatment_status text,
  _treatment_notes text DEFAULT NULL,
  _consultation_type text DEFAULT NULL,
  _practitioner_id uuid DEFAULT NULL
)
RETURNS public.appointments
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_facility uuid := public.current_user_facility_id();
  result public.appointments;
  v_patient_facility uuid;
  v_is_privileged boolean;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF _treatment_status NOT IN ('scheduled','claimed','in_progress','completed','cancelled','no_show') THEN
    RAISE EXCEPTION 'Invalid treatment status';
  END IF;
  IF NOT (
    public.has_role(uid,'admin'::public.app_role)
    OR public.has_role(uid,'it_admin'::public.app_role)
    OR public.has_role(uid,'practitioner'::public.app_role)
    OR public.has_role(uid,'nurse'::public.app_role)
    OR public.has_role(uid,'midwife'::public.app_role)
    OR public.has_role(uid,'specialist_nurse'::public.app_role)
    OR public.has_role(uid,'front_desk'::public.app_role)
  ) THEN
    RAISE EXCEPTION 'You are not authorized to edit appointments';
  END IF;

  v_is_privileged := public.has_role(uid,'admin'::public.app_role)
    OR public.has_role(uid,'it_admin'::public.app_role);

  SELECT * INTO result
  FROM public.appointments
  WHERE id = _appointment_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Appointment not found'; END IF;

  SELECT p.facility_id INTO v_patient_facility
  FROM public.patients p
  WHERE p.id = result.patient_id
  FOR SHARE;
  IF NOT FOUND OR v_patient_facility IS NULL THEN
    RAISE EXCEPTION 'Patient facility attribution is unresolved';
  END IF;

  -- TEST-0001 isolation applies before administrator exceptions.
  IF public.hms_current_user_is_test_user()
     AND (
       v_patient_facility IS DISTINCT FROM public.hms_test_facility_id()
       OR result.facility_id IS DISTINCT FROM public.hms_test_facility_id()
     ) THEN
    RAISE EXCEPTION 'Test mode is active. Test accounts can update appointments only for patients and appointments in the Harmony Health Hub Test Facility.';
  END IF;

  IF result.facility_id IS NOT NULL
     AND result.facility_id IS DISTINCT FROM v_patient_facility THEN
    RAISE EXCEPTION 'Appointment facility does not match patient facility';
  END IF;

  IF NOT v_is_privileged THEN
    IF v_facility IS NULL
       OR result.facility_id IS DISTINCT FROM v_facility
       OR v_patient_facility IS DISTINCT FROM v_facility THEN
      RAISE EXCEPTION 'Appointment or patient belongs to a different facility context';
    END IF;
  END IF;

  IF result.attending_officer_id IS DISTINCT FROM uid
     AND NOT (
       v_is_privileged
       OR public.has_role(uid,'front_desk'::public.app_role)
     ) THEN
    RAISE EXCEPTION 'Appointment is not assigned to this officer';
  END IF;

  UPDATE public.appointments
  SET scheduled_at = _scheduled_at,
      department = NULLIF(pg_catalog.btrim(_department),''),
      reason = NULLIF(pg_catalog.btrim(_reason),''),
      treatment_status = _treatment_status,
      treatment_notes = NULLIF(pg_catalog.btrim(_treatment_notes),''),
      consultation_type = COALESCE(NULLIF(pg_catalog.btrim(_consultation_type),''),consultation_type),
      practitioner_id = COALESCE(_practitioner_id,practitioner_id),
      started_at = CASE WHEN _treatment_status = 'in_progress' THEN COALESCE(started_at,pg_catalog.now()) ELSE started_at END,
      completed_at = CASE WHEN _treatment_status = 'completed' THEN COALESCE(completed_at,pg_catalog.now()) ELSE completed_at END,
      status = CASE WHEN _treatment_status = 'cancelled' THEN 'cancelled' WHEN _treatment_status = 'completed' THEN 'completed' ELSE status END,
      updated_at = pg_catalog.now()
  WHERE id = result.id
  RETURNING * INTO result;

  RETURN result;
END;
$function$;

REVOKE ALL ON FUNCTION public.update_appointment_workflow(uuid,timestamptz,text,text,text,text,text,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_appointment_workflow(uuid,timestamptz,text,text,text,text,text,uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
