-- Facility-owned, server-posted Goods Receipt workflow.
-- Stock is increased only by the approval RPC, atomically with its ledger movement.

ALTER TABLE public.pharmacy_goods_receipts
  ADD COLUMN IF NOT EXISTS facility_id uuid REFERENCES public.healthcare_facilities(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS reviewed_at timestamptz,
  ADD COLUMN IF NOT EXISTS posted_movement_id uuid REFERENCES public.pharmacy_stock_movements(id) ON DELETE RESTRICT;

CREATE UNIQUE INDEX IF NOT EXISTS pharmacy_goods_receipts_posted_movement_uidx
  ON public.pharmacy_goods_receipts (posted_movement_id)
  WHERE posted_movement_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS pharmacy_goods_receipts_facility_created_idx
  ON public.pharmacy_goods_receipts (facility_id, created_at DESC);

REVOKE ALL PRIVILEGES ON TABLE public.pharmacy_goods_receipts
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.create_pharmacy_goods_receipt(
  _inventory_id uuid,
  _quantity integer,
  _unit_cost numeric DEFAULT NULL,
  _invoice_number text DEFAULT NULL,
  _notes text DEFAULT NULL
)
RETURNS public.pharmacy_goods_receipts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
  item public.pharmacy_inventory;
  result public.pharmacy_goods_receipts;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid, 'admin')
    OR public.has_role(uid, 'it_admin')
    OR public.has_role(uid, 'pharmacist')
  ) THEN
    RAISE EXCEPTION 'Pharmacy role required';
  END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid, fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF _inventory_id IS NULL OR _quantity IS NULL OR _quantity <= 0 THEN
    RAISE EXCEPTION 'Select an inventory item and enter a positive receipt quantity';
  END IF;
  IF _unit_cost IS NOT NULL AND _unit_cost < 0 THEN
    RAISE EXCEPTION 'Unit cost cannot be negative';
  END IF;

  SELECT * INTO item
  FROM public.pharmacy_inventory
  WHERE id = _inventory_id AND facility_id = fid
  FOR SHARE;
  IF NOT FOUND OR NOT item.active THEN
    RAISE EXCEPTION 'Active inventory item is not available in the current facility';
  END IF;
  IF item.expiry_date IS NULL THEN
    RAISE EXCEPTION 'Expiry date is required before stock can be received';
  END IF;
  IF item.expiry_date < CURRENT_DATE THEN
    RAISE EXCEPTION 'Expired inventory batches cannot receive new stock';
  END IF;

  INSERT INTO public.pharmacy_goods_receipts (
    inventory_id, facility_id, drug_name, quantity, unit_cost, supplier,
    invoice_number, expiry_date, received_by, status, notes
  ) VALUES (
    item.id, fid, item.drug_name, _quantity, _unit_cost, item.supplier,
    NULLIF(pg_catalog.btrim(_invoice_number), ''), item.expiry_date,
    uid, 'pending', NULLIF(pg_catalog.btrim(_notes), '')
  )
  RETURNING * INTO result;

  RETURN result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.approve_pharmacy_goods_receipt(_receipt_id uuid)
RETURNS public.pharmacy_goods_receipts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
  receipt public.pharmacy_goods_receipts;
  item public.pharmacy_inventory;
  movement_id uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid, 'admin')
    OR public.has_role(uid, 'it_admin')
    OR public.has_role(uid, 'pharmacist')
  ) THEN
    RAISE EXCEPTION 'Pharmacy role required';
  END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid, fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;

  SELECT * INTO receipt
  FROM public.pharmacy_goods_receipts
  WHERE id = _receipt_id
  FOR UPDATE;
  IF NOT FOUND OR receipt.facility_id IS NULL OR receipt.facility_id IS DISTINCT FROM fid THEN
    RAISE EXCEPTION 'Goods Receipt is not available in the active facility';
  END IF;

  IF receipt.status = 'approved' AND receipt.posted_movement_id IS NOT NULL THEN
    RETURN receipt;
  END IF;
  IF receipt.received_by = uid THEN
    RAISE EXCEPTION 'The Goods Receipt creator cannot approve their own receipt';
  END IF;
  IF receipt.status <> 'pending' OR receipt.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only an unposted pending Goods Receipt can be approved';
  END IF;
  IF receipt.quantity IS NULL OR receipt.quantity <= 0 THEN
    RAISE EXCEPTION 'Goods Receipt quantity must be positive';
  END IF;

  SELECT * INTO item
  FROM public.pharmacy_inventory
  WHERE id = receipt.inventory_id AND facility_id = fid
  FOR UPDATE;
  IF NOT FOUND OR NOT item.active THEN
    RAISE EXCEPTION 'Receipt inventory item is missing or inactive in this facility';
  END IF;
  IF item.expiry_date IS NULL THEN
    RAISE EXCEPTION 'Expiry date is required before stock can be posted';
  END IF;
  IF item.expiry_date < CURRENT_DATE THEN
    RAISE EXCEPTION 'Expired inventory batches cannot receive stock';
  END IF;
  IF receipt.expiry_date IS DISTINCT FROM item.expiry_date THEN
    RAISE EXCEPTION 'Receipt expiry does not match the selected inventory batch';
  END IF;

  UPDATE public.pharmacy_inventory
  SET stock_quantity = stock_quantity + receipt.quantity,
      updated_at = pg_catalog.now()
  WHERE id = item.id;

  INSERT INTO public.pharmacy_stock_movements (
    inventory_id, facility_id, movement_type, quantity_delta,
    source_type, source_id, actor_id, reason
  ) VALUES (
    item.id, fid, 'goods_receipt', receipt.quantity,
    'goods_receipt', receipt.id, uid, 'Goods Receipt approved and posted'
  )
  RETURNING id INTO movement_id;

  UPDATE public.pharmacy_goods_receipts
  SET status = 'approved',
      approved_by = uid,
      approved_at = pg_catalog.now(),
      reviewed_by = uid,
      reviewed_at = pg_catalog.now(),
      posted_movement_id = movement_id
  WHERE id = receipt.id
  RETURNING * INTO receipt;

  RETURN receipt;
END;
$function$;

CREATE OR REPLACE FUNCTION public.reject_pharmacy_goods_receipt(
  _receipt_id uuid,
  _reason text
)
RETURNS public.pharmacy_goods_receipts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
  receipt public.pharmacy_goods_receipts;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid, 'admin')
    OR public.has_role(uid, 'it_admin')
    OR public.has_role(uid, 'pharmacist')
  ) THEN
    RAISE EXCEPTION 'Pharmacy role required';
  END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid, fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF pg_catalog.length(pg_catalog.btrim(COALESCE(_reason, ''))) < 10 THEN
    RAISE EXCEPTION 'A rejection reason of at least ten characters is required';
  END IF;

  SELECT * INTO receipt
  FROM public.pharmacy_goods_receipts
  WHERE id = _receipt_id AND facility_id = fid
  FOR UPDATE;
  IF NOT FOUND OR receipt.status <> 'pending' OR receipt.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only a pending, unposted Goods Receipt can be rejected';
  END IF;

  UPDATE public.pharmacy_goods_receipts
  SET status = 'rejected',
      rejection_reason = pg_catalog.btrim(_reason),
      reviewed_by = uid,
      reviewed_at = pg_catalog.now()
  WHERE id = receipt.id
  RETURNING * INTO receipt;

  RETURN receipt;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_pharmacy_goods_receipts(_limit integer DEFAULT 100)
RETURNS SETOF public.pharmacy_goods_receipts
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid, 'admin')
    OR public.has_role(uid, 'it_admin')
    OR public.has_role(uid, 'pharmacist')
  ) THEN
    RAISE EXCEPTION 'Pharmacy role required';
  END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid, fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF _limit IS NULL OR _limit < 1 OR _limit > 200 THEN
    RAISE EXCEPTION 'Goods Receipt page size must be between 1 and 200';
  END IF;

  RETURN QUERY
  SELECT gr.*
  FROM public.pharmacy_goods_receipts gr
  WHERE gr.facility_id = fid
  ORDER BY gr.created_at DESC, gr.id DESC
  LIMIT _limit;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_pharmacy_goods_receipt(uuid, integer, numeric, text, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.approve_pharmacy_goods_receipt(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.reject_pharmacy_goods_receipt(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_pharmacy_goods_receipts(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_pharmacy_goods_receipt(uuid, integer, numeric, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.approve_pharmacy_goods_receipt(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.reject_pharmacy_goods_receipt(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_pharmacy_goods_receipts(integer) TO authenticated;

NOTIFY pgrst, 'reload schema';
