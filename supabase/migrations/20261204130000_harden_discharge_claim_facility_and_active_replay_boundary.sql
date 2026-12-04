-- Tighten discharge-claim replay against the live one-active-claim-per-invoice invariant.
-- Forward-only source candidate; deployment remains blocked by migration provenance/replay gates.
BEGIN;

CREATE OR REPLACE FUNCTION public.create_discharge_insurance_claim(
  _notification_id uuid,
  _payer_name text DEFAULT NULL,
  _member_number text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_patient_id uuid;
  v_admission_id uuid;
  v_patient_facility uuid;
  v_admission_facility uuid;
  v_invoice_id uuid;
  v_invoice_patient_id uuid;
  v_invoice_facility uuid;
  v_amount numeric := 0;
  v_payer text;
  v_claim_id uuid;
  v_existing uuid;
  v_existing_payer text;
  v_existing_patient_id uuid;
  v_existing_facility_id uuid;
  v_admitted_at timestamptz;
  v_discharged_at timestamptz;
BEGIN
  IF uid IS NULL OR NOT (public.has_role(uid,'admin') OR public.has_role(uid,'accountant')) THEN
    RAISE EXCEPTION 'Accounts role required';
  END IF;

  SELECT n.related_patient_id,n.related_entity_id
    INTO v_patient_id,v_admission_id
  FROM public.notifications n
  WHERE n.id=_notification_id
    AND n.recipient_role='accountant'
    AND n.category='payment'
    AND n.title='Discharged patient ready for billing reconciliation'
  FOR UPDATE;

  IF v_patient_id IS NULL OR v_admission_id IS NULL THEN
    RAISE EXCEPTION 'Discharge billing handoff not found';
  END IF;

  -- Enforce the patient/test-facility boundary directly in this wrapper.
  v_patient_facility := public.assert_patient_facility_context(v_patient_id);

  SELECT a.admitted_at,a.discharged_at,a.facility_id
    INTO STRICT v_admitted_at,v_discharged_at,v_admission_facility
  FROM public.admissions a
  WHERE a.id=v_admission_id AND a.patient_id=v_patient_id
  FOR UPDATE;

  IF v_admission_facility IS DISTINCT FROM v_patient_facility THEN
    RAISE EXCEPTION 'Discharge admission facility does not match patient facility';
  END IF;

  -- Serialize repeated handoff processing and any other claim creation for this admission.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_admission_id::text,0));

  SELECT r.invoice_id,r.outstanding INTO v_invoice_id,v_amount
  FROM public.reconcile_discharge_billing(_notification_id) r;

  IF v_invoice_id IS NULL THEN RAISE EXCEPTION 'No invoice is available for this discharge'; END IF;

  -- Lock the invoice so different admission handoffs cannot race the unique active-claim invariant.
  SELECT i.patient_id,i.facility_id
    INTO v_invoice_patient_id,v_invoice_facility
  FROM public.invoices i
  WHERE i.id=v_invoice_id
  FOR UPDATE;

  IF NOT FOUND
     OR v_invoice_patient_id IS DISTINCT FROM v_patient_id
     OR v_invoice_facility IS DISTINCT FROM v_patient_facility THEN
    RAISE EXCEPTION 'Discharge invoice does not match patient facility';
  END IF;

  SELECT COALESCE(NULLIF(btrim(_payer_name),''),p.insurance_provider)
    INTO v_payer
  FROM public.patients p
  WHERE p.id=v_patient_id;

  IF NULLIF(btrim(v_payer),'') IS NULL THEN RAISE EXCEPTION 'Insurance payer is required'; END IF;

  -- The hosted unique index is one active claim per invoice, not one per payer.
  -- Match that invariant and allow a new draft only after rejected/voided claims.
  SELECT c.id,c.payer_name,c.patient_id,c.facility_id
    INTO v_existing,v_existing_payer,v_existing_patient_id,v_existing_facility_id
  FROM public.insurance_claims c
  WHERE c.invoice_id=v_invoice_id
    AND c.status NOT IN ('voided','rejected')
  ORDER BY c.created_at DESC
  LIMIT 1
  FOR UPDATE;

  IF v_existing IS NOT NULL THEN
    IF v_existing_patient_id IS DISTINCT FROM v_patient_id
       OR v_existing_facility_id IS DISTINCT FROM v_patient_facility THEN
      RAISE EXCEPTION 'Existing insurance claim does not match invoice patient facility';
    END IF;
    IF v_existing_payer IS DISTINCT FROM v_payer THEN
      RAISE EXCEPTION 'An active insurance claim already exists for this invoice with a different payer';
    END IF;
    RETURN jsonb_build_object('claim_id',v_existing,'invoice_id',v_invoice_id,'status','existing');
  END IF;

  IF v_amount<=0 THEN RAISE EXCEPTION 'No outstanding amount is available to claim'; END IF;

  SELECT public.create_insurance_claim_draft(
    v_patient_id,v_payer,_member_number,v_amount,v_invoice_id
  ) INTO v_claim_id;

  PERFORM public.record_system_audit(
    'discharge_insurance_claim_created','insurance','insurance_claim',v_claim_id,'info',
    jsonb_build_object(
      'patient_id',v_patient_id,
      'admission_id',v_admission_id,
      'invoice_id',v_invoice_id,
      'facility_id',v_patient_facility,
      'amount_claimed',v_amount
    )
  );

  UPDATE public.notifications
  SET is_read=true
  WHERE id=_notification_id AND recipient_role='accountant';

  RETURN jsonb_build_object(
    'claim_id',v_claim_id,
    'invoice_id',v_invoice_id,
    'amount_claimed',v_amount,
    'status','draft'
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.create_discharge_insurance_claim(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_discharge_insurance_claim(uuid,text,text) TO authenticated, service_role;

COMMIT;
