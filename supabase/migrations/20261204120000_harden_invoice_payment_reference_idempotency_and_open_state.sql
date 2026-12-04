-- Preserve invoice payment state and make explicit payment references replay-safe.
-- This is a forward-only candidate; do not apply until historical migration replay is cleared.
BEGIN;

CREATE OR REPLACE FUNCTION public.pay_selected_invoice_items(
  _invoice_id uuid,
  _item_ids uuid[],
  _method text,
  _reference text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog, public'
AS $function$
DECLARE
  item RECORD;
  pay_id UUID;
  alloc NUMERIC;
  total NUMERIC := 0;
  order_id UUID;
  uid UUID := auth.uid();
  v_method TEXT := lower(trim(coalesce(_method,'')));
  v_reference TEXT := NULLIF(btrim(_reference),'');
  v_patient_id uuid;
  v_invoice_facility uuid;
  v_patient_facility uuid;
  v_invoice_status text;
  v_existing_payment record;
  v_existing_item_ids uuid[];
  v_requested_item_ids uuid[];
  v_existing_allocated_amount numeric := 0;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT (public.has_role(uid,'admin') OR public.has_role(uid,'accountant') OR public.has_role(uid,'front_desk')) THEN
    RAISE EXCEPTION 'Billing access denied';
  END IF;
  IF _item_ids IS NULL OR cardinality(_item_ids)=0 THEN RAISE EXCEPTION 'Select at least one unpaid item'; END IF;
  IF v_method NOT IN ('cash','card','mobile_money','momo','bank_transfer','cheque','insurance','other') THEN
    RAISE EXCEPTION 'Invalid payment method';
  END IF;

  -- Serialize all collections and retries for this invoice.
  SELECT i.patient_id,i.facility_id,i.status
    INTO v_patient_id,v_invoice_facility,v_invoice_status
  FROM public.invoices i
  WHERE i.id=_invoice_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Invoice not found'; END IF;
  IF v_patient_id IS NULL THEN RAISE EXCEPTION 'Invoice has no patient'; END IF;
  PERFORM public.assert_patient_facility_context(v_patient_id);
  SELECT p.facility_id INTO v_patient_facility
  FROM public.patients p WHERE p.id=v_patient_id;
  IF v_patient_facility IS NULL OR v_invoice_facility IS DISTINCT FROM v_patient_facility THEN
    RAISE EXCEPTION 'Invoice facility does not match patient facility';
  END IF;

  -- Lock selected items before checking membership or replaying a reference.
  PERFORM 1
  FROM public.invoice_items
  WHERE invoice_id=_invoice_id AND id=ANY(_item_ids)
  ORDER BY id
  FOR UPDATE;

  IF (SELECT count(*) FROM public.invoice_items WHERE invoice_id=_invoice_id AND id=ANY(_item_ids)) <> cardinality(_item_ids) THEN
    RAISE EXCEPTION 'One or more selected invoice items do not belong to this invoice';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.invoice_items ii
    WHERE ii.invoice_id=_invoice_id AND ii.id=ANY(_item_ids)
      AND ii.facility_id IS DISTINCT FROM v_invoice_facility
  ) THEN
    RAISE EXCEPTION 'Invoice item facility does not match invoice facility';
  END IF;

  -- A non-empty external reference is the caller's retry key. Return the original
  -- payment only when method, patient/facility lineage and the exact item set match.
  -- A reused reference with different transaction details is rejected.
  IF v_reference IS NOT NULL THEN
    SELECT p.id,p.amount,p.method,p.status,p.patient_id,p.facility_id
      INTO v_existing_payment
    FROM public.payments p
    WHERE p.invoice_id=_invoice_id
      AND lower(btrim(p.reference))=lower(v_reference)
    FOR UPDATE;

    IF FOUND THEN
      SELECT COALESCE(array_agg(iip.invoice_item_id ORDER BY iip.invoice_item_id), ARRAY[]::uuid[]),
             COALESCE(sum(iip.amount),0)
        INTO v_existing_item_ids,v_existing_allocated_amount
      FROM public.invoice_item_payments iip
      WHERE iip.payment_id=v_existing_payment.id;

      SELECT COALESCE(array_agg(DISTINCT selected_item_id ORDER BY selected_item_id), ARRAY[]::uuid[])
        INTO v_requested_item_ids
      FROM unnest(_item_ids) AS selected_item(selected_item_id);

      IF v_existing_payment.method IS DISTINCT FROM v_method
         OR v_existing_payment.status IS DISTINCT FROM 'completed'
         OR v_existing_payment.patient_id IS DISTINCT FROM v_patient_id
         OR v_existing_payment.facility_id IS DISTINCT FROM v_invoice_facility
         OR v_existing_item_ids IS DISTINCT FROM v_requested_item_ids
         OR v_existing_allocated_amount IS DISTINCT FROM v_existing_payment.amount THEN
        RAISE EXCEPTION 'Payment reference already belongs to a different or incomplete transaction';
      END IF;

      RETURN jsonb_build_object(
        'invoice_id',_invoice_id,
        'payment_id',v_existing_payment.id,
        'amount',v_existing_payment.amount
      );
    END IF;
  END IF;

  IF v_invoice_status NOT IN ('pending','partially_paid') THEN
    RAISE EXCEPTION 'Payments can only be applied to open invoices';
  END IF;

  FOR item IN
    SELECT ii.*,
      GREATEST(ii.amount-COALESCE((
        SELECT SUM(ip.amount) FROM public.invoice_item_payments ip
        WHERE ip.invoice_item_id=ii.id
      ),0),0) AS due
    FROM public.invoice_items ii
    WHERE ii.invoice_id=_invoice_id AND ii.id=ANY(_item_ids)
    ORDER BY ii.id
  LOOP
    IF item.due > 0 THEN total := total + item.due; END IF;
  END LOOP;
  IF total <= 0 THEN RAISE EXCEPTION 'Selected items are already paid'; END IF;

  INSERT INTO public.payments(invoice_id,patient_id,amount,method,reference,received_by,notes)
  VALUES (_invoice_id,v_patient_id,total,v_method,v_reference,uid,'Item-level payment')
  RETURNING id INTO pay_id;

  FOR item IN
    SELECT ii.*,
      GREATEST(ii.amount-COALESCE((
        SELECT SUM(ip.amount) FROM public.invoice_item_payments ip
        WHERE ip.invoice_item_id=ii.id
      ),0),0) AS due
    FROM public.invoice_items ii
    WHERE ii.invoice_id=_invoice_id AND ii.id=ANY(_item_ids)
    ORDER BY ii.id
  LOOP
    IF item.due <= 0 THEN CONTINUE; END IF;
    alloc := item.due;
    INSERT INTO public.invoice_item_payments(invoice_item_id,payment_id,amount)
    VALUES(item.id,pay_id,alloc);
    UPDATE public.invoice_items SET paid_at=now(),paid_by=uid WHERE id=item.id;

    SELECT id INTO order_id
    FROM public.service_orders
    WHERE invoice_item_id=item.id AND status<>'cancelled'
    ORDER BY created_at DESC LIMIT 1;

    IF order_id IS NULL AND item.department IS NOT NULL THEN
      INSERT INTO public.service_orders(
        patient_id,department,service_name,amount,related_entity_id,
        invoice_id,invoice_item_id,status,requested_by,service_code,facility_id
      )
      VALUES(
        v_patient_id,item.department,item.description,item.amount,item.source_id,
        _invoice_id,item.id,'pending_payment_approval',uid,item.service_code,v_invoice_facility
      )
      RETURNING id INTO order_id;
    END IF;

    IF order_id IS NOT NULL THEN
      PERFORM public.release_service_order(order_id,'Item payment received');
    END IF;
  END LOOP;

  RETURN jsonb_build_object('invoice_id',_invoice_id,'payment_id',pay_id,'amount',total);
END;
$function$;

REVOKE ALL ON FUNCTION public.pay_selected_invoice_items(uuid,uuid[],text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pay_selected_invoice_items(uuid,uuid[],text,text) TO authenticated, service_role;

COMMIT;
