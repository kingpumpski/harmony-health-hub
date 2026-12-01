-- Forward-only transfusion witness authorization repair.
-- A witness must be a different authenticated clinical user with an active
-- membership in the same facility as the transfusion's patient and record.

CREATE OR REPLACE FUNCTION public.verify_transfusion_record(
  _record_id uuid,
  _witnessed_by uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_record public.transfusion_records%ROWTYPE;
  v_patient_facility uuid;
  v_facility uuid;
BEGIN
  IF v_user IS NULL OR NOT (
    public.has_role(v_user, 'admin'::public.app_role)
    OR public.has_role(v_user, 'practitioner'::public.app_role)
    OR public.has_role(v_user, 'nurse'::public.app_role)
    OR public.has_role(v_user, 'midwife'::public.app_role)
    OR public.has_role(v_user, 'specialist_nurse'::public.app_role)
  ) THEN
    RAISE EXCEPTION 'Clinical role required';
  END IF;

  IF _witnessed_by IS NULL THEN
    RAISE EXCEPTION 'Independent witness is required';
  END IF;
  IF _witnessed_by = v_user THEN
    RAISE EXCEPTION 'The administering actor cannot self-witness a transfusion';
  END IF;

  SELECT t.* INTO v_record
  FROM public.transfusion_records t
  WHERE t.id = _record_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Transfusion record not found';
  END IF;

  SELECT p.facility_id INTO v_patient_facility
  FROM public.patients p
  WHERE p.id = v_record.patient_id;

  IF v_patient_facility IS NULL
    OR (v_record.facility_id IS NOT NULL AND v_record.facility_id <> v_patient_facility) THEN
    RAISE EXCEPTION 'Transfusion and patient facility attribution must be reconciled before verification';
  END IF;
  v_facility := COALESCE(v_record.facility_id, v_patient_facility);

  IF NOT EXISTS (
    SELECT 1 FROM public.facility_memberships fm
    WHERE fm.user_id = v_user
      AND fm.facility_id = v_facility
      AND fm.is_active IS TRUE
  ) THEN
    RAISE EXCEPTION 'Verifier must have active membership at the patient facility';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.facility_memberships fm
    JOIN public.user_roles ur ON ur.user_id = fm.user_id
    WHERE fm.user_id = _witnessed_by
      AND fm.facility_id = v_facility
      AND fm.is_active IS TRUE
      AND ur.role IN (
        'admin'::public.app_role,
        'practitioner'::public.app_role,
        'nurse'::public.app_role,
        'midwife'::public.app_role,
        'specialist_nurse'::public.app_role
      )
  ) THEN
    RAISE EXCEPTION 'Witness must be eligible clinical staff with active membership at the patient facility';
  END IF;

  IF v_record.status <> 'issued' THEN
    RAISE EXCEPTION 'Only an issued transfusion can be independently verified';
  END IF;
  IF v_record.consent_confirmed IS NOT TRUE THEN
    RAISE EXCEPTION 'Documented transfusion consent is required';
  END IF;
  IF NULLIF(trim(COALESCE(v_record.unit_identifier, '')), '') IS NULL THEN
    RAISE EXCEPTION 'Blood-unit identifier is required';
  END IF;

  UPDATE public.transfusion_records
  SET compatibility_checked = true,
      witnessed_by = _witnessed_by,
      facility_id = COALESCE(facility_id, v_facility),
      updated_at = now()
  WHERE id = _record_id;

  PERFORM public.record_system_audit(
    'transfusion_verified',
    'clinical',
    'transfusion_records',
    _record_id,
    'critical',
    jsonb_build_object(
      'record_id', _record_id,
      'patient_id', v_record.patient_id,
      'facility_id', v_facility,
      'verified_by', v_user,
      'witnessed_by', _witnessed_by,
      'timestamp', now()
    )
  );

  RETURN jsonb_build_object(
    'record_id', _record_id,
    'compatibility_checked', true,
    'witnessed_by', _witnessed_by,
    'facility_id', v_facility
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_transfusion_verification_context(_record_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_record public.transfusion_records%ROWTYPE;
  v_patient_facility uuid;
  v_facility uuid;
  v_witnesses jsonb;
BEGIN
  IF v_user IS NULL OR NOT (
    public.has_role(v_user, 'admin'::public.app_role)
    OR public.has_role(v_user, 'practitioner'::public.app_role)
    OR public.has_role(v_user, 'nurse'::public.app_role)
    OR public.has_role(v_user, 'midwife'::public.app_role)
    OR public.has_role(v_user, 'specialist_nurse'::public.app_role)
  ) THEN
    RAISE EXCEPTION 'Clinical role required';
  END IF;

  SELECT t.* INTO v_record
  FROM public.transfusion_records t
  WHERE t.id = _record_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Transfusion record not found';
  END IF;

  SELECT p.facility_id INTO v_patient_facility
  FROM public.patients p
  WHERE p.id = v_record.patient_id;

  IF v_patient_facility IS NULL
    OR (v_record.facility_id IS NOT NULL AND v_record.facility_id <> v_patient_facility) THEN
    RAISE EXCEPTION 'Transfusion and patient facility attribution must be reconciled before witness lookup';
  END IF;
  v_facility := COALESCE(v_record.facility_id, v_patient_facility);

  IF NOT EXISTS (
    SELECT 1 FROM public.facility_memberships fm
    WHERE fm.user_id = v_user
      AND fm.facility_id = v_facility
      AND fm.is_active IS TRUE
  ) THEN
    RAISE EXCEPTION 'Clinical staff must have active membership at the patient facility';
  END IF;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'user_id', eligible.user_id,
        'display_name', eligible.display_name,
        'roles', to_jsonb(eligible.roles)
      )
      ORDER BY eligible.display_name
    ),
    '[]'::jsonb
  )
  INTO v_witnesses
  FROM (
    SELECT
      p.id AS user_id,
      concat_ws(' ', p.first_name, p.last_name) AS display_name,
      array_agg(DISTINCT ur.role::text ORDER BY ur.role::text) AS roles
    FROM public.profiles p
    JOIN public.facility_memberships fm
      ON fm.user_id = p.id
     AND fm.facility_id = v_facility
     AND fm.is_active IS TRUE
    JOIN public.user_roles ur ON ur.user_id = p.id
    WHERE p.id <> v_user
      AND ur.role IN (
        'admin'::public.app_role,
        'practitioner'::public.app_role,
        'nurse'::public.app_role,
        'midwife'::public.app_role,
        'specialist_nurse'::public.app_role
      )
    GROUP BY p.id, p.first_name, p.last_name
  ) eligible;

  RETURN jsonb_build_object(
    'record_id', v_record.id,
    'status', v_record.status,
    'compatibility_checked', v_record.compatibility_checked,
    'witnessed_by', v_record.witnessed_by,
    'facility_id', v_facility,
    'witnesses', v_witnesses
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.verify_transfusion_record(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.verify_transfusion_record(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.get_transfusion_verification_context(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_transfusion_verification_context(uuid) TO authenticated;

COMMENT ON FUNCTION public.verify_transfusion_record(uuid, uuid) IS
  'Server-authoritative transfusion verification; verifier and independent witness must have active membership at the patient facility.';
COMMENT ON FUNCTION public.get_transfusion_verification_context(uuid) IS
  'Returns transfusion verification state and eligible independent witnesses for the patient facility only.';
