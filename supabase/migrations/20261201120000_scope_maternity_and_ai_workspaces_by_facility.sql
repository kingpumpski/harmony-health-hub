-- Forward-only tenant isolation repair for maternity and AI operational read workspaces.
-- SECURITY DEFINER readers must enforce facility scope explicitly; table RLS does not protect these reads.

BEGIN;

CREATE OR REPLACE FUNCTION public.get_maternity_workspace(
  _limit integer DEFAULT 200,
  _episode_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_episodes jsonb;
  v_observations jsonb;
  v_facility uuid := public.current_user_facility_id();
  v_platform_admin boolean;
  v_limit integer := least(greatest(coalesce(_limit, 200), 1), 500);
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT (
    public.has_role(auth.uid(), 'admin'::public.app_role)
    OR public.has_role(auth.uid(), 'it_admin'::public.app_role)
    OR public.has_role(auth.uid(), 'system_superuser'::public.app_role)
    OR public.has_role(auth.uid(), 'practitioner'::public.app_role)
    OR public.has_role(auth.uid(), 'nurse'::public.app_role)
    OR public.has_role(auth.uid(), 'midwife'::public.app_role)
    OR public.has_role(auth.uid(), 'specialist_nurse'::public.app_role)
  ) THEN
    RAISE EXCEPTION 'Maternity access is not permitted';
  END IF;

  v_platform_admin :=
    public.has_role(auth.uid(), 'admin'::public.app_role)
    OR public.has_role(auth.uid(), 'it_admin'::public.app_role)
    OR public.has_role(auth.uid(), 'system_superuser'::public.app_role);

  IF NOT v_platform_admin AND v_facility IS NULL THEN
    RAISE EXCEPTION 'An active facility is required for maternity workspace access';
  END IF;

  IF _episode_id IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM public.maternity_episodes me
    JOIN public.patients p ON p.id = me.patient_id
    WHERE me.id = _episode_id
      AND me.facility_id IS NOT NULL
      AND p.facility_id = me.facility_id
      AND (v_platform_admin AND v_facility IS NULL OR me.facility_id = v_facility)
  ) THEN
    RAISE EXCEPTION 'Maternity episode not found or outside the active facility context';
  END IF;

  SELECT COALESCE(
    pg_catalog.jsonb_agg(pg_catalog.to_jsonb(e) ORDER BY e.created_at DESC),
    '[]'::jsonb
  )
  INTO v_episodes
  FROM (
    SELECT
      me.id, me.patient_id, me.gravida, me.para, me.lmp, me.edd,
      me.risk_level, me.status, me.notes, me.created_at
    FROM public.maternity_episodes me
    JOIN public.patients p ON p.id = me.patient_id
    WHERE p.status <> 'inactive'
      AND me.facility_id IS NOT NULL
      AND p.facility_id = me.facility_id
      AND (v_platform_admin AND v_facility IS NULL OR me.facility_id = v_facility)
      AND (_episode_id IS NULL OR me.id = _episode_id)
    ORDER BY me.created_at DESC
    LIMIT v_limit
  ) e;

  SELECT COALESCE(
    pg_catalog.jsonb_agg(pg_catalog.to_jsonb(o) ORDER BY o.observed_at DESC),
    '[]'::jsonb
  )
  INTO v_observations
  FROM (
    SELECT
      mo.id, mo.episode_id, mo.observed_at, mo.blood_pressure,
      mo.pulse, mo.temperature, mo.fetal_heart_rate,
      mo.contractions_per_10_min, mo.cervical_dilation_cm,
      mo.effacement_percent, mo.station, mo.membrane_status, mo.notes
    FROM public.maternity_observations mo
    JOIN public.maternity_episodes me ON me.id = mo.episode_id
    JOIN public.patients p ON p.id = me.patient_id
    WHERE _episode_id IS NOT NULL
      AND mo.episode_id = _episode_id
      AND p.status <> 'inactive'
      AND me.facility_id IS NOT NULL
      AND p.facility_id = me.facility_id
      AND (v_platform_admin AND v_facility IS NULL OR me.facility_id = v_facility)
    ORDER BY mo.observed_at DESC
    LIMIT 20
  ) o;

  RETURN pg_catalog.jsonb_build_object(
    'episodes', v_episodes,
    'observations', v_observations
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.get_maternity_workspace(integer, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_maternity_workspace(integer, uuid) TO authenticated;

-- The operational workspace is another SECURITY DEFINER surface. Its AI branch
-- previously returned sessions from every facility even though the underlying
-- table has a facility-lineage column and restrictive RLS policy.
DO $migration$
DECLARE
  v_definition text;
  v_anchor text := 'SELECT id,specialist,status,review_status,created_at,model_provider,model_name FROM public.ai_clinical_sessions
      ORDER BY created_at DESC LIMIT v_limit';
  v_replacement text := 'SELECT s.id,s.specialist,s.status,s.review_status,s.created_at,s.model_provider,s.model_name
      FROM public.ai_clinical_sessions s
      JOIN public.patients p ON p.id=s.patient_id
      WHERE p.status <> ''inactive''
        AND s.facility_id IS NOT NULL
        AND p.facility_id=s.facility_id
        AND (v_platform_admin AND v_facility IS NULL OR s.facility_id=v_facility)
      ORDER BY s.created_at DESC LIMIT v_limit';
BEGIN
  v_definition := pg_catalog.pg_get_functiondef(
    'public.get_operational_workspace(text,integer)'::regprocedure
  );

  IF pg_catalog.strpos(v_definition, v_anchor) = 0 THEN
    RAISE EXCEPTION 'Expected AI workspace query anchor was not found; refusing partial facility repair';
  END IF;

  IF (
    pg_catalog.length(v_definition)
    - pg_catalog.length(pg_catalog.replace(v_definition, v_anchor, ''))
  ) <> pg_catalog.length(v_anchor) THEN
    RAISE EXCEPTION 'AI workspace query anchor is ambiguous; refusing partial facility repair';
  END IF;

  v_definition := pg_catalog.replace(v_definition, v_anchor, v_replacement);
  IF pg_catalog.strpos(v_definition, v_replacement) = 0
     OR pg_catalog.strpos(v_definition, v_anchor) <> 0 THEN
    RAISE EXCEPTION 'AI workspace facility replacement did not produce the expected definition';
  END IF;

  EXECUTE v_definition;
END;
$migration$;

REVOKE ALL ON FUNCTION public.get_operational_workspace(text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_operational_workspace(text, integer) TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
