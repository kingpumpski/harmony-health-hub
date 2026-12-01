-- Limit canteen queue data to meal-service requirements and enforce matching facility lineage.
-- Historical function and UI are retained as history; the replacement is forward-only.

BEGIN;

DROP FUNCTION IF EXISTS public.get_canteen_active_patient_orders();

CREATE FUNCTION public.get_canteen_active_patient_orders()
RETURNS TABLE (
  order_id UUID,
  patient_id UUID,
  patient_code TEXT,
  patient_name TEXT,
  meal_type TEXT,
  scheduled_for TIMESTAMPTZ,
  order_status TEXT,
  plan_type TEXT,
  dietary_restrictions TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid UUID := auth.uid();
  v_facility UUID;
  v_platform_superuser BOOLEAN;
BEGIN
  IF uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  v_platform_superuser := public.has_role(uid, 'system_superuser');
  IF NOT (
    v_platform_superuser
    OR public.has_role(uid, 'admin')
    OR public.has_role(uid, 'canteen')
  ) THEN
    RAISE EXCEPTION 'Canteen or administrator role required';
  END IF;

  v_facility := public.current_user_facility_id();
  IF NOT v_platform_superuser AND v_facility IS NULL THEN
    RAISE EXCEPTION 'Select an active facility to access canteen patient orders';
  END IF;

  RETURN QUERY
  SELECT
    mo.id,
    p.id,
    p.patient_code,
    pg_catalog.concat_ws(' ', p.first_name, p.last_name),
    mo.meal_type,
    mo.scheduled_for,
    mo.status,
    mp.plan_type,
    mp.restrictions
  FROM public.meal_orders mo
  JOIN public.patients p ON p.id = mo.patient_id
  LEFT JOIN public.meal_plans mp
    ON mp.id = mo.meal_plan_id
   AND mp.patient_id = p.id
   AND mp.facility_id = mo.facility_id
  WHERE mo.status <> 'delivered'
    AND p.status <> 'inactive'
    AND mo.scheduled_for >= pg_catalog.now() - INTERVAL '2 hours'
    AND mo.scheduled_for < pg_catalog.now() + INTERVAL '36 hours'
    -- Enforce valid order-to-patient lineage for every caller, including platform superusers.
    AND mo.facility_id IS NOT NULL
    AND p.facility_id = mo.facility_id
    AND (mo.meal_plan_id IS NULL OR mp.id IS NOT NULL)
    AND (
      v_platform_superuser
      OR (
        mo.facility_id = v_facility
        AND p.facility_id = v_facility
      )
    )
  ORDER BY mo.scheduled_for ASC, p.last_name ASC, p.first_name ASC;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_canteen_active_patient_orders() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_canteen_active_patient_orders() TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
