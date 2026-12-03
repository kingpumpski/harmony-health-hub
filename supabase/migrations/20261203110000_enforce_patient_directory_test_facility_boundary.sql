-- Enforce TEST-0001 isolation in the SECURITY DEFINER patient directory.
-- Non-test platform administrators retain their existing global-search behavior.
BEGIN;
CREATE OR REPLACE FUNCTION public.get_patient_directory(_query text DEFAULT NULL, _limit integer DEFAULT 300)
RETURNS TABLE(id uuid, patient_code text, first_name text, last_name text, phone text, ghana_card_number text, status text, insurance_provider text, insurance_number text, membership_type text, membership_expires_at timestamp with time zone)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  active_facility uuid := public.current_user_facility_id();
  q text := NULLIF(pg_catalog.btrim(coalesce(_query,'')), '');
  lim integer := least(greatest(coalesce(_limit,300),1),1000);
  is_platform_admin boolean;
  can_sensitive boolean;
  is_test_user boolean := public.hms_current_user_is_test_user();
  test_facility uuid;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;

  -- Test accounts are always scoped to TEST-0001, even when they carry a
  -- platform administrator role. This must run before platform-role handling.
  IF is_test_user THEN
    test_facility := public.hms_test_facility_id();
    IF test_facility IS NULL THEN
      RAISE EXCEPTION 'Test mode is active but the TEST-0001 facility is not configured';
    END IF;
    active_facility := test_facility;
  END IF;

  IF NOT (
    public.has_role(uid,'admin'::public.app_role)
    OR public.has_role(uid,'it_admin'::public.app_role)
    OR public.has_role(uid,'system_superuser'::public.app_role)
    OR public.has_role(uid,'practitioner'::public.app_role)
    OR public.has_role(uid,'nurse'::public.app_role)
    OR public.has_role(uid,'midwife'::public.app_role)
    OR public.has_role(uid,'specialist_nurse'::public.app_role)
    OR public.has_role(uid,'lab_technician'::public.app_role)
    OR public.has_role(uid,'radiologist'::public.app_role)
    OR public.has_role(uid,'radiology_technician'::public.app_role)
    OR public.has_role(uid,'pharmacist'::public.app_role)
    OR public.has_role(uid,'accountant'::public.app_role)
    OR public.has_role(uid,'front_desk'::public.app_role)
    OR public.has_role(uid,'canteen'::public.app_role)
  ) THEN
    RAISE EXCEPTION 'Not authorized to access the staff patient directory';
  END IF;

  is_platform_admin := public.has_role(uid,'admin'::public.app_role)
    OR public.has_role(uid,'it_admin'::public.app_role)
    OR public.has_role(uid,'system_superuser'::public.app_role);

  can_sensitive := is_platform_admin
    OR public.has_role(uid,'practitioner'::public.app_role)
    OR public.has_role(uid,'nurse'::public.app_role)
    OR public.has_role(uid,'midwife'::public.app_role)
    OR public.has_role(uid,'specialist_nurse'::public.app_role)
    OR public.has_role(uid,'accountant'::public.app_role)
    OR public.has_role(uid,'front_desk'::public.app_role);

  IF NOT is_platform_admin AND active_facility IS NULL THEN
    RAISE EXCEPTION 'An active facility is required to search patient records';
  END IF;

  RETURN QUERY
  SELECT
    p.id,p.patient_code,p.first_name,p.last_name,p.phone,
    CASE WHEN can_sensitive THEN p.ghana_card_number ELSE NULL END,
    p.status::text,
    CASE WHEN can_sensitive THEN p.insurance_provider ELSE NULL END,
    CASE WHEN can_sensitive THEN p.insurance_number ELSE NULL END,
    CASE WHEN can_sensitive THEN p.membership_type ELSE NULL END,
    CASE WHEN can_sensitive THEN p.membership_expires_at ELSE NULL END
  FROM public.patients p
  WHERE coalesce(p.status,'active') <> 'inactive'
    AND (is_platform_admin AND active_facility IS NULL OR p.facility_id = active_facility)
    AND (
      q IS NULL OR p.patient_code ILIKE '%' || q || '%' OR p.first_name ILIKE '%' || q || '%'
      OR p.last_name ILIKE '%' || q || '%' OR p.phone ILIKE '%' || q || '%'
      OR p.ghana_card_number ILIKE '%' || q || '%' OR p.email ILIKE '%' || q || '%'
    )
  ORDER BY p.created_at DESC
  LIMIT lim;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_patient_directory(text,integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_patient_directory(text,integer) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;
