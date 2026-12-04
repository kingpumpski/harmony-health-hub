-- Independently scope insurance reconciliation context reads.
-- The caller's prior worklist filter is not an authorization boundary for this RPC.
BEGIN;

CREATE OR REPLACE FUNCTION public.get_insurance_claim_reconciliation_context(
  _claim_ids uuid[] DEFAULT NULL::uuid[]
)
RETURNS TABLE(
  claim_id uuid,
  invoice_id uuid,
  insurance_company_id uuid,
  insurer_code text,
  insurer_name text,
  invoice_insurance_total numeric
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_test_user boolean := public.hms_current_user_is_test_user();
  v_facility_id uuid := public.current_user_facility_id();
  v_global_platform_admin boolean;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid, 'admin')
    OR public.has_role(uid, 'accountant')
  ) THEN
    RAISE EXCEPTION 'Accounts role required';
  END IF;

  -- Preserve the established global admin view only for non-test identities
  -- that have no active facility. Test identities always use TEST-0001.
  v_global_platform_admin :=
    NOT v_test_user
    AND v_facility_id IS NULL
    AND public.has_role(uid, 'admin');

  RETURN QUERY
  SELECT
    c.id,
    c.invoice_id,
    COALESCE(c.insurance_company_id, p.insurance_company_id, ic.insurance_company_id),
    COALESCE(co.code, co2.code),
    COALESCE(co.name, co2.name),
    COALESCE(SUM(GREATEST(COALESCE(ii.insurance_charge, 0), 0)), 0)::numeric
  FROM public.insurance_claims c
  JOIN public.patients p ON p.id = c.patient_id
  JOIN public.invoices i ON i.id = c.invoice_id AND i.patient_id = c.patient_id
  LEFT JOIN public.insurance_companies co ON co.id = c.insurance_company_id
  LEFT JOIN LATERAL (
    SELECT x.insurance_company_id
    FROM public.insurance_cases x
    WHERE x.patient_id = c.patient_id
      AND x.eligibility_status = 'eligible'
      AND COALESCE(c.facility_id, i.facility_id, p.facility_id) IS NOT NULL
      AND x.facility_id = COALESCE(c.facility_id, i.facility_id, p.facility_id)
    ORDER BY x.updated_at DESC
    LIMIT 1
  ) ic ON true
  LEFT JOIN public.insurance_companies co2
    ON co2.id = COALESCE(p.insurance_company_id, ic.insurance_company_id)
  LEFT JOIN public.invoice_items ii
    ON ii.invoice_id = c.invoice_id
    AND (ii.facility_id IS NULL OR ii.facility_id = i.facility_id)
    AND (ii.patient_id IS NULL OR ii.patient_id = c.patient_id)
  WHERE p.status <> 'inactive'
    AND (_claim_ids IS NULL OR c.id = ANY(_claim_ids))
    AND (
      v_global_platform_admin
      OR (
        COALESCE(c.facility_id, i.facility_id, p.facility_id) IS NOT NULL
        AND (c.facility_id IS NULL OR c.facility_id = i.facility_id OR i.facility_id IS NULL)
        AND (p.facility_id IS NULL OR p.facility_id = i.facility_id OR i.facility_id IS NULL)
        AND (c.facility_id IS NULL OR c.facility_id = p.facility_id OR p.facility_id IS NULL)
        AND public.current_user_has_facility_access(
          COALESCE(c.facility_id, i.facility_id, p.facility_id)
        )
      )
    )
  GROUP BY
    c.id, c.invoice_id, c.insurance_company_id,
    p.insurance_company_id, ic.insurance_company_id,
    co.code, co.name, co2.code, co2.name;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_insurance_claim_reconciliation_context(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_insurance_claim_reconciliation_context(uuid[]) TO authenticated, service_role;

COMMIT;
