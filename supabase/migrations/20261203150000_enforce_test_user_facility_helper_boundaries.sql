-- Enforce TEST-0001 as the first and exclusive facility boundary for
-- designated test identities, including system-superuser test accounts.
-- Preserve ordinary non-test administrator and service-role behavior.
BEGIN;

CREATE OR REPLACE FUNCTION public.current_user_facility_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT CASE
    WHEN public.hms_current_user_is_test_user() THEN public.hms_test_facility_id()
    WHEN public.has_role((SELECT auth.uid()), 'system_superuser'::public.app_role) THEN (
      SELECT uaf.facility_id
      FROM public.user_active_facilities uaf
      JOIN public.healthcare_facilities hf ON hf.id = uaf.facility_id AND hf.is_active = true
      WHERE uaf.user_id = (SELECT auth.uid())
      LIMIT 1
    )
    ELSE COALESCE(
      (
        SELECT uaf.facility_id
        FROM public.user_active_facilities uaf
        JOIN public.facility_memberships fm
          ON fm.user_id = uaf.user_id AND fm.facility_id = uaf.facility_id AND fm.is_active = true
        WHERE uaf.user_id = (SELECT auth.uid())
          AND EXISTS (SELECT 1 FROM public.healthcare_facilities hf WHERE hf.id = uaf.facility_id AND hf.is_active = true)
        LIMIT 1
      ),
      (
        SELECT fm.facility_id
        FROM public.facility_memberships fm
        JOIN public.healthcare_facilities hf ON hf.id = fm.facility_id AND hf.is_active = true
        WHERE fm.user_id = (SELECT auth.uid()) AND fm.is_active = true
        GROUP BY fm.facility_id
        HAVING count(*) = 1
        ORDER BY fm.facility_id
        LIMIT 1
      )
    )
  END;
$function$;

CREATE OR REPLACE FUNCTION public.has_facility_access(_user_id uuid, _facility_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog, public'
AS $function$
  SELECT CASE
    WHEN _user_id IS NOT NULL
      AND public.hms_test_mode_enabled()
      AND EXISTS (
        SELECT 1 FROM public.hms_test_users tu
        WHERE tu.user_id = _user_id AND tu.enabled = true
      )
    THEN _facility_id IS NOT NULL AND _facility_id = public.hms_test_facility_id()
    ELSE
      EXISTS (
        SELECT 1 FROM public.user_roles ur
        WHERE ur.user_id = _user_id AND ur.role = 'system_superuser'::public.app_role
      )
      OR EXISTS (
        SELECT 1
        FROM public.user_active_facilities uaf
        JOIN public.facility_memberships fm
          ON fm.user_id = uaf.user_id AND fm.facility_id = uaf.facility_id AND fm.is_active = true
        JOIN public.healthcare_facilities hf ON hf.id = uaf.facility_id AND hf.is_active = true
        WHERE uaf.user_id = _user_id AND uaf.facility_id = _facility_id
      )
      OR (
        (SELECT count(*) FROM public.facility_memberships fm
         WHERE fm.user_id = _user_id AND fm.is_active = true) = 1
        AND EXISTS (
          SELECT 1 FROM public.facility_memberships fm
          JOIN public.healthcare_facilities hf ON hf.id = fm.facility_id AND hf.is_active = true
          WHERE fm.user_id = _user_id AND fm.facility_id = _facility_id AND fm.is_active = true
        )
      );
  END;
$function$;

CREATE OR REPLACE FUNCTION public.current_user_has_facility_access(_facility_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog, public'
AS $function$
  SELECT CASE
    WHEN public.hms_current_user_is_test_user()
    THEN _facility_id IS NOT NULL AND _facility_id = public.hms_test_facility_id()
    ELSE
      public.has_facility_access((SELECT auth.uid()), _facility_id)
      OR (
        (SELECT auth.uid()) IS NOT NULL
        AND private.current_user_has_facility_data_scope(_facility_id, 'patient_read')
      )
  END;
$function$;

CREATE OR REPLACE FUNCTION private.current_user_has_facility_data_scope(
  _target_facility_id uuid,
  _scope_code text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT CASE
    WHEN public.hms_current_user_is_test_user()
    THEN _target_facility_id IS NOT NULL
      AND _target_facility_id = public.hms_test_facility_id()
    ELSE
      auth.uid() IS NOT NULL
      AND _target_facility_id IS NOT NULL
      AND (
        public.current_user_has_role('system_superuser')
        OR _target_facility_id = public.current_user_facility_id()
        OR EXISTS (
          SELECT 1
          FROM public.facility_data_sharing_agreements a
          JOIN public.facility_data_sharing_agreement_scopes s ON s.agreement_id = a.id
          WHERE a.status = 'active'
            AND now() >= a.effective_from
            AND (a.effective_to IS NULL OR now() < a.effective_to)
            AND s.scope_code = _scope_code
            AND (
              (a.facility_a_id = public.current_user_facility_id() AND a.facility_b_id = _target_facility_id)
              OR
              (a.facility_b_id = public.current_user_facility_id() AND a.facility_a_id = _target_facility_id)
            )
            AND a.facility_a_approved_by IS NOT NULL
            AND a.facility_b_approved_by IS NOT NULL
        )
      )
  END;
$function$;

CREATE OR REPLACE FUNCTION public.set_active_facility_context(_facility_id uuid)
RETURNS public.healthcare_facilities
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  result public.healthcare_facilities;
  v_test boolean := public.hms_current_user_is_test_user();
  v_test_facility uuid := public.hms_test_facility_id();
  v_is_superuser boolean := public.has_role(auth.uid(), 'system_superuser'::public.app_role);
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  IF v_test AND v_test_facility IS NULL THEN
    RAISE EXCEPTION 'Test mode is active but TEST-0001 is not configured';
  END IF;
  IF v_test AND _facility_id IS DISTINCT FROM v_test_facility THEN
    RAISE EXCEPTION 'Test mode restricts this account to the Harmony Health Hub Test Facility (TEST-0001)';
  END IF;

  SELECT hf.* INTO result
  FROM public.healthcare_facilities hf
  WHERE hf.id = _facility_id AND hf.is_active = true;
  IF result.id IS NULL THEN RAISE EXCEPTION 'Active facility is required'; END IF;

  IF NOT (
    v_is_superuser
    OR public.has_role(uid, 'admin'::public.app_role)
    OR public.has_role(uid, 'it_admin'::public.app_role)
    OR (v_test AND _facility_id = v_test_facility)
    OR public.has_facility_access(uid, _facility_id)
  ) THEN
    RAISE EXCEPTION 'Facility access required';
  END IF;

  INSERT INTO public.user_active_facilities(user_id, facility_id, updated_at)
  VALUES (uid, _facility_id, pg_catalog.now())
  ON CONFLICT (user_id) DO UPDATE
    SET facility_id = EXCLUDED.facility_id, updated_at = EXCLUDED.updated_at;

  RETURN result;
END;
$function$;

-- The clinician result RPCs retain a legacy ownership fallback for rows whose
-- facility lineage is entirely NULL. That fallback is valid for ordinary
-- users, but must not bypass TEST-0001 isolation.
CREATE OR REPLACE FUNCTION public.get_clinician_imaging_results(_limit integer DEFAULT 100)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  result jsonb;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT (
    public.has_role(uid, 'admin') OR public.has_role(uid, 'practitioner')
    OR public.has_role(uid, 'nurse') OR public.has_role(uid, 'midwife')
    OR public.has_role(uid, 'specialist_nurse')
  ) THEN RAISE EXCEPTION 'Clinical report access is not permitted'; END IF;

  _limit := LEAST(GREATEST(COALESCE(_limit, 100), 1), 300);

  SELECT COALESCE(jsonb_agg(row_data ORDER BY updated_at DESC), '[]'::jsonb)
  INTO result
  FROM (
    SELECT io.updated_at,
      jsonb_build_object(
        'id', io.id, 'patient_id', io.patient_id, 'study_name', io.study_name,
        'modality', io.modality, 'priority', COALESCE(io.priority, 'routine'),
        'report', io.report, 'impression', io.impression, 'encounter_id', io.encounter_id,
        'created_at', io.created_at, 'updated_at', io.updated_at, 'completed_at', io.completed_at,
        'acknowledged_at', io.acknowledged_at, 'acknowledged_by', io.acknowledged_by,
        'clinical_indication', io.clinical_indication, 'prescriber_id', io.requested_by,
        'prescriber_name', NULLIF(trim(COALESCE(req.first_name, '') || ' ' || COALESCE(req.last_name, '')), ''),
        'diagnoses', COALESCE((
          SELECT jsonb_agg(jsonb_build_object('id', d.id, 'diagnosis', d.diagnosis,
            'icd_code', d.icd_code, 'is_principal', d.is_principal)
            ORDER BY d.is_principal DESC, d.created_at ASC)
          FROM public.diagnoses d
          WHERE d.encounter_id = io.encounter_id AND d.patient_id = io.patient_id
        ), '[]'::jsonb),
        'patients', jsonb_build_object('id', p.id, 'first_name', p.first_name,
          'last_name', p.last_name, 'patient_code', p.patient_code)
      ) AS row_data
    FROM public.imaging_orders io
    JOIN public.patients p ON p.id = io.patient_id
    LEFT JOIN public.encounters e ON e.id = io.encounter_id
    LEFT JOIN public.profiles req ON req.id = io.requested_by
    WHERE io.status = 'completed'
      AND (NULLIF(trim(COALESCE(io.report, '')), '') IS NOT NULL
        OR NULLIF(trim(COALESCE(io.impression, '')), '') IS NOT NULL)
      AND (
        (COALESCE(io.facility_id, e.facility_id, p.facility_id) IS NOT NULL
          AND public.current_user_has_facility_access(COALESCE(io.facility_id, e.facility_id, p.facility_id)))
        OR (
          COALESCE(io.facility_id, e.facility_id, p.facility_id) IS NULL
          AND NOT public.hms_current_user_is_test_user()
          AND (io.requested_by = uid OR e.practitioner_id = uid)
        )
      )
    ORDER BY io.updated_at DESC
    LIMIT _limit
  ) q;

  RETURN result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_clinician_lab_results(_limit integer DEFAULT 100)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  result jsonb;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT (
    public.has_role(uid, 'admin') OR public.has_role(uid, 'practitioner')
    OR public.has_role(uid, 'nurse') OR public.has_role(uid, 'midwife')
    OR public.has_role(uid, 'specialist_nurse')
  ) THEN RAISE EXCEPTION 'Clinical report access is not permitted'; END IF;

  _limit := LEAST(GREATEST(COALESCE(_limit, 100), 1), 300);

  SELECT COALESCE(jsonb_agg(row_data ORDER BY approved_at DESC NULLS LAST), '[]'::jsonb)
  INTO result
  FROM (
    SELECT r.approved_at,
      jsonb_build_object(
        'id', r.id, 'lab_order_id', o.id, 'patient_id', o.patient_id,
        'encounter_id', o.encounter_id, 'test_name', o.test_name, 'test_category', o.test_category,
        'priority', COALESCE(o.priority, 'routine'), 'clinical_notes', o.clinical_notes,
        'result_data', r.result_data, 'parameter_results', r.parameter_results,
        'result_text', r.result_data ->> 'value', 'interpretation', r.interpretation,
        'is_abnormal', COALESCE(r.is_abnormal, false), 'status', r.status,
        'entered_at', r.entered_at, 'approved_at', r.approved_at,
        'acknowledged_at', r.acknowledged_at, 'acknowledged_by', r.acknowledged_by,
        'numeric_value', r.numeric_value, 'unit', r.unit,
        'reference_low', r.reference_low, 'reference_high', r.reference_high,
        'abnormal_flag', r.abnormal_flag, 'prescriber_id', o.ordered_by,
        'prescriber_name', NULLIF(trim(COALESCE(req.first_name, '') || ' ' || COALESCE(req.last_name, '')), ''),
        'diagnoses', COALESCE((
          SELECT jsonb_agg(jsonb_build_object('id', d.id, 'diagnosis', d.diagnosis,
            'icd_code', d.icd_code, 'is_principal', d.is_principal)
            ORDER BY d.is_principal DESC, d.created_at ASC)
          FROM public.diagnoses d
          WHERE d.encounter_id = o.encounter_id AND d.patient_id = o.patient_id
        ), '[]'::jsonb),
        'patients', jsonb_build_object('id', p.id, 'first_name', p.first_name,
          'last_name', p.last_name, 'patient_code', p.patient_code)
      ) AS row_data
    FROM public.lab_results r
    JOIN public.lab_orders o ON o.id = r.lab_order_id
    JOIN public.patients p ON p.id = o.patient_id
    LEFT JOIN public.encounters e ON e.id = o.encounter_id
    LEFT JOIN public.profiles req ON req.id = o.ordered_by
    WHERE r.status = 'approved' AND o.status = 'approved'
      AND (
        (COALESCE(o.facility_id, e.facility_id, p.facility_id) IS NOT NULL
          AND public.current_user_has_facility_access(COALESCE(o.facility_id, e.facility_id, p.facility_id)))
        OR (
          COALESCE(o.facility_id, e.facility_id, p.facility_id) IS NULL
          AND NOT public.hms_current_user_is_test_user()
          AND (o.ordered_by = uid OR e.practitioner_id = uid)
        )
      )
    ORDER BY r.approved_at DESC NULLS LAST
    LIMIT _limit
  ) q;

  RETURN result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.acknowledge_imaging_result(_result_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  rows_changed integer;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT (
    public.has_role(uid, 'admin') OR public.has_role(uid, 'practitioner')
    OR public.has_role(uid, 'nurse') OR public.has_role(uid, 'midwife')
    OR public.has_role(uid, 'specialist_nurse')
  ) THEN RAISE EXCEPTION 'Not authorised'; END IF;

  UPDATE public.imaging_orders io
  SET acknowledged_at = COALESCE(io.acknowledged_at, now()),
      acknowledged_by = COALESCE(io.acknowledged_by, uid)
  WHERE io.id = _result_id AND io.status = 'completed'
    AND EXISTS (
      SELECT 1
      FROM public.patients p
      LEFT JOIN public.encounters e ON e.id = io.encounter_id
      WHERE p.id = io.patient_id
        AND (
          (COALESCE(io.facility_id, e.facility_id, p.facility_id) IS NOT NULL
            AND public.current_user_has_facility_access(COALESCE(io.facility_id, e.facility_id, p.facility_id)))
          OR (
            COALESCE(io.facility_id, e.facility_id, p.facility_id) IS NULL
            AND NOT public.hms_current_user_is_test_user()
            AND (io.requested_by = uid OR e.practitioner_id = uid)
          )
        )
    );

  GET DIAGNOSTICS rows_changed = ROW_COUNT;
  RETURN rows_changed > 0;
END;
$function$;

CREATE OR REPLACE FUNCTION public.acknowledge_lab_result(_result_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  rows_changed integer;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT (
    public.has_role(uid, 'admin') OR public.has_role(uid, 'practitioner')
    OR public.has_role(uid, 'nurse') OR public.has_role(uid, 'midwife')
    OR public.has_role(uid, 'specialist_nurse')
  ) THEN RAISE EXCEPTION 'Not authorised'; END IF;

  UPDATE public.lab_results r
  SET acknowledged_at = COALESCE(r.acknowledged_at, now()),
      acknowledged_by = COALESCE(r.acknowledged_by, uid)
  FROM public.lab_orders o
  WHERE r.id = _result_id AND r.lab_order_id = o.id
    AND r.status = 'approved' AND o.status = 'approved'
    AND EXISTS (
      SELECT 1
      FROM public.patients p
      LEFT JOIN public.encounters e ON e.id = o.encounter_id
      WHERE p.id = o.patient_id
        AND (
          (COALESCE(o.facility_id, e.facility_id, p.facility_id) IS NOT NULL
            AND public.current_user_has_facility_access(COALESCE(o.facility_id, e.facility_id, p.facility_id)))
          OR (
            COALESCE(o.facility_id, e.facility_id, p.facility_id) IS NULL
            AND NOT public.hms_current_user_is_test_user()
            AND (o.ordered_by = uid OR e.practitioner_id = uid)
          )
        )
    );

  GET DIAGNOSTICS rows_changed = ROW_COUNT;
  RETURN rows_changed > 0;
END;
$function$;

-- Restore the exact intended execution audiences found in the live catalog.
REVOKE ALL ON FUNCTION public.current_user_facility_id() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.current_user_facility_id() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.has_facility_access(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.has_facility_access(uuid, uuid) TO service_role;

REVOKE ALL ON FUNCTION public.current_user_has_facility_access(uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.current_user_has_facility_access(uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION private.current_user_has_facility_data_scope(uuid, text) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION private.current_user_has_facility_data_scope(uuid, text) TO authenticated;

REVOKE ALL ON FUNCTION public.set_active_facility_context(uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.set_active_facility_context(uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.get_clinician_imaging_results(integer) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_clinician_imaging_results(integer) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.get_clinician_lab_results(integer) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_clinician_lab_results(integer) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.acknowledge_imaging_result(uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.acknowledge_imaging_result(uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.acknowledge_lab_result(uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.acknowledge_lab_result(uuid) TO authenticated, service_role;

COMMIT;
