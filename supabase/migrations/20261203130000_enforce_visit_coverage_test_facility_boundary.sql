-- Apply TEST-0001 isolation before platform-role facility bypasses in
-- visit-coverage activation. Preserve the existing role and write contracts.
BEGIN;

CREATE OR REPLACE FUNCTION public.activate_patient_visit_coverage(
  _patient_id uuid,
  _source text,
  _appointment_id uuid DEFAULT NULL::uuid,
  _authorization_date date DEFAULT CURRENT_DATE
)
RETURNS public.patient_visit_authorizations
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  coverage RECORD;
  result public.patient_visit_authorizations;
  uid uuid := auth.uid();
  v_facility uuid := public.current_user_facility_id();
  v_patient_facility uuid;
  v_appointment_facility uuid;
  is_test_user boolean := public.hms_current_user_is_test_user();
  test_facility uuid;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF _source NOT IN ('appointment','accounts') THEN RAISE EXCEPTION 'Invalid activation source'; END IF;

  IF NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'accountant') OR public.has_role(uid,'front_desk')
    OR public.has_role(uid,'practitioner') OR public.has_role(uid,'nurse')
    OR public.has_role(uid,'midwife') OR public.has_role(uid,'specialist_nurse')
    OR public.has_role(uid,'lab_technician') OR public.has_role(uid,'radiologist')
    OR public.has_role(uid,'radiology_technician') OR public.has_role(uid,'pharmacist')
  ) THEN
    RAISE EXCEPTION 'Only authorised staff can activate visit coverage';
  END IF;

  -- Resolve and enforce test facility before any admin/IT-admin exception.
  IF is_test_user THEN
    test_facility := public.hms_test_facility_id();
    IF test_facility IS NULL THEN
      RAISE EXCEPTION 'Test mode is active but the TEST-0001 facility is not configured';
    END IF;
  END IF;

  SELECT facility_id INTO v_patient_facility
  FROM public.patients
  WHERE id=_patient_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Patient does not exist'; END IF;
  IF v_patient_facility IS NULL THEN RAISE EXCEPTION 'Patient facility attribution is unresolved'; END IF;

  IF is_test_user THEN
    IF v_patient_facility IS DISTINCT FROM test_facility THEN
      RAISE EXCEPTION 'Test mode is active. Visit coverage can be activated only for patients in TEST-0001.';
    END IF;
  ELSIF NOT (public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')) THEN
    IF v_facility IS NULL OR v_patient_facility IS DISTINCT FROM v_facility THEN
      RAISE EXCEPTION 'Patient belongs to a different facility context';
    END IF;
  END IF;

  IF _appointment_id IS NOT NULL THEN
    SELECT facility_id INTO v_appointment_facility
    FROM public.appointments
    WHERE id=_appointment_id AND patient_id=_patient_id
    FOR UPDATE;

    IF NOT FOUND THEN RAISE EXCEPTION 'Appointment does not belong to this patient'; END IF;
    IF v_appointment_facility IS NULL THEN RAISE EXCEPTION 'Appointment facility attribution is unresolved'; END IF;

    IF is_test_user THEN
      IF v_appointment_facility IS DISTINCT FROM test_facility THEN
        RAISE EXCEPTION 'Test mode is active. Visit coverage can be activated only for appointments in TEST-0001.';
      END IF;
    ELSIF NOT (public.has_role(uid,'admin') OR public.has_role(uid,'it_admin'))
       AND v_appointment_facility IS DISTINCT FROM v_facility THEN
      RAISE EXCEPTION 'Appointment belongs to a different facility context';
    END IF;
  END IF;

  SELECT * INTO coverage FROM public.patient_coverage_details(_patient_id);
  IF coverage.coverage_type IS NULL THEN
    RAISE EXCEPTION 'Patient has no active insurance or partnered-company coverage';
  END IF;

  INSERT INTO public.patient_visit_authorizations(
    patient_id,authorization_date,coverage_type,payer_name,activated_by,
    activation_source,appointment_id,active
  )
  VALUES(
    _patient_id,_authorization_date,coverage.coverage_type,coverage.payer_name,uid,
    _source,_appointment_id,true
  )
  ON CONFLICT(patient_id,authorization_date) DO UPDATE SET
    coverage_type=EXCLUDED.coverage_type,
    payer_name=EXCLUDED.payer_name,
    activated_by=EXCLUDED.activated_by,
    activation_source=EXCLUDED.activation_source,
    appointment_id=COALESCE(EXCLUDED.appointment_id,patient_visit_authorizations.appointment_id),
    active=true
  RETURNING * INTO result;

  RETURN result;
END;
$function$;

REVOKE ALL ON FUNCTION public.activate_patient_visit_coverage(uuid,text,uuid,date)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.activate_patient_visit_coverage(uuid,text,uuid,date)
  TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
