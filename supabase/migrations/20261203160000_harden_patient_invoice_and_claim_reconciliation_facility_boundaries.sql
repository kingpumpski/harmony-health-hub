-- Enforce patient facility lineage for self-service invoice reads in test mode
-- and for insurance claim-to-invoice reconciliation writes.
-- Forward-only candidate; do not apply until historical migration preflight and
-- clean PostgreSQL 17 replay are complete.

CREATE OR REPLACE FUNCTION public.get_patient_invoice_summary(_limit integer DEFAULT 100)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_patient uuid;
  v_patient_facility uuid;
  v_test_facility uuid;
  v_limit integer := greatest(1, least(coalesce(_limit, 100), 100));
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT p.id, p.facility_id INTO v_patient, v_patient_facility
  FROM public.patients p
  WHERE p.user_id = v_uid
     OR (p.user_id IS NULL AND lower(p.email) = lower((auth.jwt() ->> 'email')))
  ORDER BY (p.user_id = v_uid) DESC, p.created_at DESC
  LIMIT 1;
  IF v_patient IS NULL THEN RAISE EXCEPTION 'Patient billing profile not found'; END IF;

  IF public.hms_current_user_is_test_user() THEN
    v_test_facility := public.hms_test_facility_id();
    IF v_test_facility IS NULL THEN
      RAISE EXCEPTION 'Test mode is active but the TEST-0001 facility is not configured';
    END IF;
    IF v_patient_facility IS DISTINCT FROM v_test_facility THEN
      RAISE EXCEPTION 'Test mode patient billing access is limited to TEST-0001';
    END IF;
  END IF;

  RETURN coalesce((
    SELECT jsonb_agg(to_jsonb(x) ORDER BY x.created_at DESC)
    FROM (
      SELECT i.id, i.invoice_number, i.created_at, i.total_amount,
             i.paid_amount, i.outstanding_amount, i.status, i.notes
      FROM public.invoices i
      WHERE i.patient_id = v_patient
      ORDER BY i.created_at DESC
      LIMIT v_limit
    ) x
  ), '[]'::jsonb);
END;
$function$;

CREATE OR REPLACE FUNCTION public.reconcile_insurance_claim_to_invoice(_claim_id uuid)
RETURNS public.insurance_claims
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  c public.insurance_claims;
  v_company uuid;
  v_insurance numeric := 0;
  v_invoice_patient uuid;
  v_invoice_facility uuid;
  v_facility uuid;
BEGIN
  IF uid IS NULL OR NOT (public.has_role(uid,'admin') OR public.has_role(uid,'accountant')) THEN
    RAISE EXCEPTION 'Accounts role required';
  END IF;
  SELECT * INTO c FROM public.insurance_claims WHERE id = _claim_id FOR UPDATE;
  IF c.id IS NULL THEN RAISE EXCEPTION 'Claim not found'; END IF;
  IF c.status IN ('paid','voided') THEN RAISE EXCEPTION 'Closed claim cannot be reconciled'; END IF;

  v_facility := public.assert_patient_facility_context(c.patient_id);
  SELECT i.patient_id, i.facility_id INTO v_invoice_patient, v_invoice_facility
  FROM public.invoices i WHERE i.id = c.invoice_id FOR SHARE;

  IF v_invoice_patient IS DISTINCT FROM c.patient_id THEN
    RAISE EXCEPTION 'Claim invoice does not belong to claim patient';
  END IF;
  IF v_invoice_facility IS DISTINCT FROM v_facility
     OR c.facility_id IS DISTINCT FROM v_facility THEN
    RAISE EXCEPTION 'Claim, invoice and patient must belong to the authorized facility';
  END IF;

  SELECT p.insurance_company_id INTO v_company
  FROM public.patients p WHERE p.id = c.patient_id;
  IF v_company IS NULL THEN
    SELECT x.insurance_company_id INTO v_company
    FROM public.insurance_cases x
    WHERE x.patient_id = c.patient_id
      AND x.facility_id = v_facility
      AND x.eligibility_status = 'eligible'
    ORDER BY x.updated_at DESC LIMIT 1;
  END IF;

  SELECT coalesce(sum(greatest(coalesce(ii.insurance_charge,0),0)),0)
    INTO v_insurance
  FROM public.invoice_items ii WHERE ii.invoice_id = c.invoice_id;

  UPDATE public.insurance_claims
  SET insurance_company_id = coalesce(insurance_company_id, v_company),
      amount_approved = least(coalesce(amount_approved, v_insurance),
                              coalesce(c.amount_claimed,0), v_insurance),
      updated_at = now()
  WHERE id = _claim_id RETURNING * INTO c;

  PERFORM public.record_system_audit(
    'insurance_claim_reconciled_to_invoice','insurance','insurance_claim',c.id,'info',
    jsonb_build_object('invoice_id',c.invoice_id,'facility_id',v_facility,
      'insurance_total',v_insurance,'amount_claimed',c.amount_claimed,
      'amount_approved',c.amount_approved,'actor_id',uid)
  );
  RETURN c;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_patient_invoice_summary(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_patient_invoice_summary(integer) TO authenticated;
REVOKE ALL ON FUNCTION public.reconcile_insurance_claim_to_invoice(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reconcile_insurance_claim_to_invoice(uuid) TO authenticated;
