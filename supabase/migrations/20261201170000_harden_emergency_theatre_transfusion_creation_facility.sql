-- Forward-only facility attribution and patient/encounter consistency for
-- emergency, theatre and transfusion creation RPCs.
-- Existing RPC signatures and clinical workflow rules are preserved.

CREATE OR REPLACE FUNCTION public.create_emergency_case(
  _patient_id uuid,
  _chief_complaint text,
  _acuity text DEFAULT 'urgent'::text,
  _arrival_mode text DEFAULT 'walk_in'::text,
  _assigned_officer uuid DEFAULT NULL::uuid
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_id uuid;
  v_assigned uuid;
  v_priority text;
  v_facility uuid;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'practitioner') OR public.has_role(uid,'nurse')
    OR public.has_role(uid,'midwife') OR public.has_role(uid,'front_desk')
  ) THEN RAISE EXCEPTION 'Emergency operations role required'; END IF;
  IF _patient_id IS NULL OR NULLIF(pg_catalog.btrim(_chief_complaint),'') IS NULL
    THEN RAISE EXCEPTION 'Patient and chief complaint are required'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.patients
    WHERE id=_patient_id AND COALESCE(status,'active')<>'inactive'
  ) THEN RAISE EXCEPTION 'Patient not found or inactive'; END IF;

  v_facility := public.assert_patient_facility_context(_patient_id);
  IF v_facility IS NULL THEN RAISE EXCEPTION 'Patient facility attribution is unresolved'; END IF;

  IF _acuity NOT IN ('resuscitation','emergency','urgent','less_urgent','non_urgent')
    THEN RAISE EXCEPTION 'Invalid emergency acuity'; END IF;
  IF _arrival_mode NOT IN ('walk_in','ambulance','referral','other')
    THEN RAISE EXCEPTION 'Invalid emergency arrival mode'; END IF;
  IF _assigned_officer IS NOT NULL AND _assigned_officer <> uid
     AND NOT public.has_role(uid,'admin') AND NOT public.has_role(uid,'it_admin')
    THEN RAISE EXCEPTION 'Only an administrator may assign another officer during creation'; END IF;

  v_priority := CASE _acuity
    WHEN 'resuscitation' THEN 'critical'
    WHEN 'emergency' THEN 'critical'
    WHEN 'urgent' THEN 'urgent'
    WHEN 'less_urgent' THEN 'moderate'
    ELSE 'routine'
  END;
  v_assigned := coalesce(_assigned_officer,uid);

  INSERT INTO public.emergency_cases(
    patient_id, facility_id, arrival_mode, triage_priority, chief_complaint,
    assigned_officer, status
  )
  VALUES(
    _patient_id, v_facility, _arrival_mode, v_priority,
    pg_catalog.btrim(_chief_complaint), v_assigned, 'waiting'
  )
  RETURNING id INTO v_id;

  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.create_theatre_case(
  _patient_id uuid,
  _procedure_name text,
  _scheduled_start timestamptz DEFAULT NULL,
  _theatre_name text DEFAULT NULL,
  _urgency text DEFAULT 'elective',
  _surgeon_id uuid DEFAULT NULL,
  _anesthetist_id uuid DEFAULT NULL,
  _encounter_id uuid DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_id uuid;
  v_patient uuid;
  v_status text;
  v_patient_facility uuid;
  v_encounter_facility uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin')
    OR public.has_role(uid,'practitioner')
    OR public.has_role(uid,'nurse')
    OR public.has_role(uid,'midwife')
  ) THEN
    RAISE EXCEPTION 'Not authorized to create theatre cases';
  END IF;
  IF _patient_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.patients
    WHERE id=_patient_id AND COALESCE(status,'active')<>'inactive'
  ) THEN
    RAISE EXCEPTION 'Patient not found or inactive';
  END IF;
  PERFORM public.assert_patient_facility_context(_patient_id);
  SELECT facility_id INTO v_patient_facility
  FROM public.patients WHERE id=_patient_id;
  IF v_patient_facility IS NULL THEN
    RAISE EXCEPTION 'Patient facility attribution is unresolved';
  END IF;
  IF NULLIF(pg_catalog.btrim(_procedure_name),'') IS NULL THEN
    RAISE EXCEPTION 'Patient and procedure are required';
  END IF;
  IF _encounter_id IS NOT NULL THEN
    SELECT patient_id,status,facility_id
    INTO v_patient,v_status,v_encounter_facility
    FROM public.encounters WHERE id=_encounter_id;
    IF NOT FOUND OR v_patient<>_patient_id THEN
      RAISE EXCEPTION 'Encounter does not belong to the selected patient';
    END IF;
    IF v_encounter_facility IS DISTINCT FROM v_patient_facility THEN
      RAISE EXCEPTION 'Encounter facility does not match patient facility';
    END IF;
    IF v_status IN ('completed','cancelled') THEN
      RAISE EXCEPTION 'Cannot create a theatre case for a completed or cancelled encounter';
    END IF;
  END IF;
  INSERT INTO public.theatre_cases(
    patient_id,facility_id,procedure_name,surgeon_id,anaesthetist_id,
    scheduled_at,theatre,status,created_by,encounter_id
  )
  VALUES(
    _patient_id,v_patient_facility,pg_catalog.btrim(_procedure_name),
    _surgeon_id,_anesthetist_id,_scheduled_start,
    NULLIF(pg_catalog.btrim(COALESCE(_theatre_name,'')),''),
    COALESCE(NULLIF(pg_catalog.btrim(_urgency),''),'elective'),
    uid,_encounter_id
  )
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.create_transfusion_record(
  _patient_id uuid,
  _blood_product text,
  _unit_identifier text,
  _blood_group text DEFAULT NULL,
  _consent_confirmed boolean DEFAULT false,
  _encounter_id uuid DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_id uuid;
  v_patient uuid;
  v_status text;
  v_patient_facility uuid;
  v_encounter_facility uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin')
    OR public.has_role(uid,'practitioner')
    OR public.has_role(uid,'nurse')
    OR public.has_role(uid,'midwife')
  ) THEN
    RAISE EXCEPTION 'Not authorized to create transfusion records';
  END IF;
  IF _patient_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.patients
    WHERE id=_patient_id AND COALESCE(status,'active')<>'inactive'
  ) THEN
    RAISE EXCEPTION 'Patient not found or inactive';
  END IF;
  PERFORM public.assert_patient_facility_context(_patient_id);
  SELECT facility_id INTO v_patient_facility
  FROM public.patients WHERE id=_patient_id;
  IF v_patient_facility IS NULL THEN
    RAISE EXCEPTION 'Patient facility attribution is unresolved';
  END IF;
  IF NULLIF(pg_catalog.btrim(_blood_product),'') IS NULL THEN
    RAISE EXCEPTION 'Patient and blood product are required';
  END IF;
  IF _consent_confirmed IS NOT TRUE THEN
    RAISE EXCEPTION 'Documented transfusion consent must be confirmed before scheduling';
  END IF;
  IF _encounter_id IS NOT NULL THEN
    SELECT patient_id,status,facility_id
    INTO v_patient,v_status,v_encounter_facility
    FROM public.encounters WHERE id=_encounter_id;
    IF NOT FOUND OR v_patient<>_patient_id THEN
      RAISE EXCEPTION 'Encounter does not belong to the selected patient';
    END IF;
    IF v_encounter_facility IS DISTINCT FROM v_patient_facility THEN
      RAISE EXCEPTION 'Encounter facility does not match patient facility';
    END IF;
    IF v_status IN ('completed','cancelled') THEN
      RAISE EXCEPTION 'Cannot schedule transfusion for a completed or cancelled encounter';
    END IF;
  END IF;
  INSERT INTO public.transfusion_records(
    patient_id,facility_id,blood_group,component,unit_identifier,
    consent_confirmed,status,encounter_id
  )
  VALUES(
    _patient_id,v_patient_facility,
    NULLIF(pg_catalog.btrim(COALESCE(_blood_group,'')),''),
    pg_catalog.btrim(_blood_product),
    NULLIF(pg_catalog.btrim(COALESCE(_unit_identifier,'')),''),
    true,'issued',_encounter_id
  )
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_emergency_case(uuid,text,text,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_emergency_case(uuid,text,text,text,uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.create_theatre_case(uuid,text,timestamptz,text,text,uuid,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_theatre_case(uuid,text,timestamptz,text,text,uuid,uuid,uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.create_transfusion_record(uuid,text,text,text,boolean,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_transfusion_record(uuid,text,text,text,boolean,uuid) TO authenticated;
