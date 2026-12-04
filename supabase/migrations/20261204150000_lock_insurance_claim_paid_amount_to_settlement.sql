-- Keep insurance claim paid totals server-authoritative until a remittance ledger exists.
-- Depends on 20261204140000_restore_insurance_claim_event_relation.sql for status event writes.
BEGIN;

CREATE OR REPLACE FUNCTION public.update_insurance_claim_financials(
  _claim_id uuid,
  _amount_approved numeric DEFAULT NULL,
  _amount_paid numeric DEFAULT NULL,
  _claim_number text DEFAULT NULL,
  _rejection_reason text DEFAULT NULL
)
RETURNS public.insurance_claims
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog, public'
AS $function$
DECLARE
  uid UUID := auth.uid();
  c public.insurance_claims%ROWTYPE;
  v_approved NUMERIC;
  v_paid NUMERIC;
BEGIN
  IF uid IS NULL OR NOT (public.has_role(uid,'admin') OR public.has_role(uid,'accountant')) THEN
    RAISE EXCEPTION 'Accounts role required';
  END IF;

  SELECT * INTO c
  FROM public.insurance_claims
  WHERE id=_claim_id
  FOR UPDATE;

  IF c.id IS NULL THEN RAISE EXCEPTION 'Claim not found'; END IF;
  PERFORM public.assert_patient_facility_context(c.patient_id);
  IF c.facility_id IS DISTINCT FROM (
    SELECT p.facility_id FROM public.patients p WHERE p.id=c.patient_id
  ) THEN
    RAISE EXCEPTION 'Insurance claim facility does not match patient facility';
  END IF;
  IF c.invoice_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.invoices i
    WHERE i.id=c.invoice_id AND i.patient_id=c.patient_id
      AND i.facility_id=c.facility_id
  ) THEN
    RAISE EXCEPTION 'Insurance claim invoice does not match patient and facility';
  END IF;
  IF c.status IN ('paid','voided') THEN RAISE EXCEPTION 'Closed claim cannot be edited'; END IF;

  IF _amount_paid IS NOT NULL AND _amount_paid IS DISTINCT FROM c.amount_paid THEN
    RAISE EXCEPTION 'Paid amount is controlled by verified insurer settlement records';
  END IF;

  v_approved := COALESCE(_amount_approved,c.amount_approved);
  v_paid := c.amount_paid;

  IF v_approved IS NOT NULL AND v_approved < 0 THEN
    RAISE EXCEPTION 'Approved amount cannot be negative';
  END IF;
  IF v_paid < 0 THEN
    RAISE EXCEPTION 'Paid amount cannot be negative';
  END IF;
  IF v_approved IS NOT NULL AND v_approved > COALESCE(c.amount_claimed,0) THEN
    RAISE EXCEPTION 'Approved amount cannot exceed claimed amount';
  END IF;
  IF v_paid > COALESCE(v_approved,0) THEN
    RAISE EXCEPTION 'Paid amount cannot exceed approved amount';
  END IF;

  UPDATE public.insurance_claims
  SET amount_approved=COALESCE(_amount_approved,amount_approved),
      claim_number=COALESCE(NULLIF(trim(_claim_number),''),claim_number),
      rejection_reason=COALESCE(_rejection_reason,rejection_reason)
  WHERE id=_claim_id
  RETURNING * INTO c;

  PERFORM public.record_system_audit(
    'insurance_claim_financials_updated','insurance','insurance_claim',_claim_id,'warning',
    jsonb_build_object(
      'patient_id',c.patient_id,
      'invoice_id',c.invoice_id,
      'amount_claimed',c.amount_claimed,
      'amount_approved',c.amount_approved,
      'amount_paid',c.amount_paid,
      'actor_id',uid
    )
  );

  RETURN c;
END;
$function$;

CREATE OR REPLACE FUNCTION public.transition_insurance_claim_canonical(
  _claim_id uuid,
  _status text,
  _amount_approved numeric DEFAULT NULL,
  _amount_paid numeric DEFAULT NULL,
  _rejection_reason text DEFAULT NULL,
  _notes text DEFAULT NULL
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog, public'
AS $function$
DECLARE
  c public.insurance_claims%ROWTYPE;
  uid UUID := auth.uid();
  v_approved NUMERIC;
  v_paid NUMERIC;
  v_from TEXT;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT (public.has_role(uid,'admin') OR public.has_role(uid,'accountant')) THEN
    RAISE EXCEPTION 'Accounts role required';
  END IF;
  IF _status NOT IN ('submitted','acknowledged','under_review','approved','partially_approved','rejected','paid','resubmission_required','voided') THEN
    RAISE EXCEPTION 'Invalid claim status';
  END IF;

  SELECT * INTO c FROM public.insurance_claims WHERE id=_claim_id FOR UPDATE;
  IF c.id IS NULL THEN RAISE EXCEPTION 'Claim not found'; END IF;
  PERFORM public.assert_patient_facility_context(c.patient_id);
  IF c.facility_id IS DISTINCT FROM (
    SELECT p.facility_id FROM public.patients p WHERE p.id=c.patient_id
  ) THEN
    RAISE EXCEPTION 'Insurance claim facility does not match patient facility';
  END IF;
  IF c.invoice_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.invoices i
    WHERE i.id=c.invoice_id AND i.patient_id=c.patient_id
      AND i.facility_id=c.facility_id
  ) THEN
    RAISE EXCEPTION 'Insurance claim invoice does not match patient and facility';
  END IF;
  v_from := c.status;

  IF v_from IN ('paid','voided') THEN
    RAISE EXCEPTION 'Closed claim cannot change status';
  END IF;

  IF _status='paid' THEN
    RAISE EXCEPTION 'Claim cannot be marked paid without a verified insurer settlement';
  END IF;
  IF _amount_paid IS NOT NULL AND _amount_paid IS DISTINCT FROM c.amount_paid THEN
    RAISE EXCEPTION 'Paid amount is controlled by verified insurer settlement records';
  END IF;

  IF _status='submitted' AND v_from NOT IN ('draft','resubmission_required') THEN
    RAISE EXCEPTION 'Claim can only be submitted from draft or resubmission required';
  END IF;
  IF _status='acknowledged' AND v_from <> 'submitted' THEN
    RAISE EXCEPTION 'Claim must be submitted before acknowledgement';
  END IF;
  IF _status='under_review' AND v_from <> 'acknowledged' THEN
    RAISE EXCEPTION 'Claim must be acknowledged before review';
  END IF;
  IF _status IN ('approved','partially_approved','rejected','resubmission_required') AND v_from <> 'under_review' THEN
    RAISE EXCEPTION 'Claim must be under review before adjudication';
  END IF;

  v_approved := COALESCE(_amount_approved,c.amount_approved);
  v_paid := c.amount_paid;

  IF v_approved IS NOT NULL AND v_approved < 0 THEN RAISE EXCEPTION 'Approved amount cannot be negative'; END IF;
  IF v_paid < 0 THEN RAISE EXCEPTION 'Paid amount cannot be negative'; END IF;
  IF v_approved IS NOT NULL AND v_approved > COALESCE(c.amount_claimed,0) THEN
    RAISE EXCEPTION 'Approved amount exceeds claimed amount';
  END IF;
  IF v_paid > COALESCE(v_approved,0) THEN
    RAISE EXCEPTION 'Paid amount exceeds approved amount';
  END IF;
  IF _status IN ('approved','partially_approved') AND v_approved IS NULL THEN
    RAISE EXCEPTION 'Approved amount is required for adjudication';
  END IF;
  IF _status='rejected' AND NULLIF(trim(COALESCE(_rejection_reason,'')),'') IS NULL THEN
    RAISE EXCEPTION 'Rejection reason is required';
  END IF;

  UPDATE public.insurance_claims
  SET status=_status,
      amount_approved=COALESCE(_amount_approved,amount_approved),
      rejection_reason=CASE WHEN _status='rejected' THEN COALESCE(NULLIF(trim(_rejection_reason),''),rejection_reason) ELSE rejection_reason END,
      submitted_at=CASE WHEN _status='submitted' AND submitted_at IS NULL THEN now() ELSE submitted_at END,
      adjudicated_at=CASE WHEN _status IN ('approved','partially_approved','rejected') THEN COALESCE(adjudicated_at,now()) ELSE adjudicated_at END,
      updated_at=now()
  WHERE id=_claim_id;

  INSERT INTO public.insurance_claim_events(claim_id,event_type,from_status,to_status,notes,actor_id)
  VALUES (_claim_id,'status_changed',v_from,_status,_notes,uid);

  RETURN jsonb_build_object('claim_id',_claim_id,'status',_status,'amount_approved',v_approved,'amount_paid',v_paid);
END;
$function$;

REVOKE ALL ON FUNCTION public.update_insurance_claim_financials(uuid,numeric,numeric,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_insurance_claim_financials(uuid,numeric,numeric,text,text) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text) TO authenticated, service_role;

COMMIT;
