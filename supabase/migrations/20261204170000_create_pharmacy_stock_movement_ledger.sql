-- Establish a transactionally consistent movement ledger for pharmacy stock.
-- Existing quantities are preserved as explicit cutover opening balances. Their
-- earlier source documents are unknown and are not reconstructed here.

CREATE TABLE public.pharmacy_stock_movements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inventory_id uuid NOT NULL REFERENCES public.pharmacy_inventory(id) ON DELETE RESTRICT,
  facility_id uuid,
  movement_type text NOT NULL CHECK (movement_type IN (
    'opening_balance',
    'dispense',
    'pos_sale',
    'goods_receipt',
    'adjustment',
    'return',
    'transfer_in',
    'transfer_out',
    'wastage',
    'expiry',
    'reversal'
  )),
  quantity_delta integer NOT NULL CHECK (quantity_delta <> 0),
  source_type text NOT NULL CHECK (length(btrim(source_type)) > 0),
  source_id uuid NOT NULL,
  actor_id uuid,
  reason text,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  CONSTRAINT pharmacy_stock_movements_source_inventory_key
    UNIQUE (source_type, source_id, inventory_id)
);

CREATE INDEX pharmacy_stock_movements_facility_created_idx
  ON public.pharmacy_stock_movements (facility_id, created_at DESC);
CREATE INDEX pharmacy_stock_movements_inventory_created_idx
  ON public.pharmacy_stock_movements (inventory_id, created_at DESC);

ALTER TABLE public.pharmacy_stock_movements ENABLE ROW LEVEL SECURITY;

-- No direct client or service-role table access. Trusted SECURITY DEFINER
-- workflow RPCs owned by the migration owner append movements atomically.
REVOKE ALL PRIVILEGES ON TABLE public.pharmacy_stock_movements
  FROM PUBLIC, anon, authenticated, service_role;

LOCK TABLE public.pharmacy_inventory IN SHARE ROW EXCLUSIVE MODE;

INSERT INTO public.pharmacy_stock_movements (
  inventory_id,
  facility_id,
  movement_type,
  quantity_delta,
  source_type,
  source_id,
  actor_id,
  reason
)
SELECT
  i.id,
  i.facility_id,
  'opening_balance',
  i.stock_quantity,
  'legacy_opening_balance',
  i.id,
  NULL,
  'Cutover opening balance snapshot; historical transaction lineage was not available.'
FROM public.pharmacy_inventory i
WHERE i.stock_quantity <> 0
ON CONFLICT (source_type, source_id, inventory_id) DO NOTHING;

CREATE OR REPLACE FUNCTION private.validate_pharmacy_stock_movement_facility()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  v_inventory_facility uuid;
BEGIN
  SELECT i.facility_id INTO v_inventory_facility
  FROM public.pharmacy_inventory i
  WHERE i.id = NEW.inventory_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pharmacy inventory item does not exist';
  END IF;
  IF NEW.facility_id IS DISTINCT FROM v_inventory_facility THEN
    RAISE EXCEPTION 'Stock movement facility must match its inventory item facility';
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION private.reject_pharmacy_stock_movement_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
BEGIN
  RAISE EXCEPTION 'Pharmacy stock movements are append-only; record a compensating movement instead';
END;
$function$;

REVOKE ALL ON FUNCTION private.validate_pharmacy_stock_movement_facility()
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION private.reject_pharmacy_stock_movement_mutation()
  FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER pharmacy_stock_movement_validate_facility
  BEFORE INSERT ON public.pharmacy_stock_movements
  FOR EACH ROW
  EXECUTE FUNCTION private.validate_pharmacy_stock_movement_facility();

CREATE TRIGGER pharmacy_stock_movement_append_only
  BEFORE UPDATE OR DELETE ON public.pharmacy_stock_movements
  FOR EACH ROW
  EXECUTE FUNCTION private.reject_pharmacy_stock_movement_mutation();

CREATE OR REPLACE FUNCTION private.guard_pharmacy_inventory_facility_after_movements()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.facility_id IS DISTINCT FROM OLD.facility_id
    AND EXISTS (
      SELECT 1
      FROM public.pharmacy_stock_movements m
      WHERE m.inventory_id = OLD.id
    ) THEN
    RAISE EXCEPTION 'Inventory facility cannot be reassigned after stock movement history exists; use a controlled transfer workflow';
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.guard_pharmacy_inventory_facility_after_movements()
  FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER pharmacy_inventory_facility_movement_history_guard
  BEFORE UPDATE OF facility_id ON public.pharmacy_inventory
  FOR EACH ROW
  EXECUTE FUNCTION private.guard_pharmacy_inventory_facility_after_movements();

CREATE OR REPLACE FUNCTION public.confirm_pharmacy_dispense(_plan_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  p public.pharmacy_dispensing_plans;
  i public.pharmacy_inventory;
  r public.prescriptions;
  so public.service_orders;
  uid uuid := auth.uid();
  pf uuid;
  total_quantity integer;
  next_dispensed integer;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid, 'admin')
    OR public.has_role(uid, 'it_admin')
    OR public.has_role(uid, 'pharmacist')
  ) THEN
    RAISE EXCEPTION 'Pharmacy role required';
  END IF;

  SELECT * INTO p
  FROM public.pharmacy_dispensing_plans
  WHERE id = _plan_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Dispensing plan not found'; END IF;

  pf := public.assert_patient_facility_context(p.patient_id);
  IF p.facility_id IS NULL OR p.facility_id IS DISTINCT FROM pf THEN
    RAISE EXCEPTION 'Dispensing plan facility attribution is unresolved or mismatched';
  END IF;

  SELECT * INTO r
  FROM public.prescriptions
  WHERE id = p.prescription_id
  FOR UPDATE;
  IF NOT FOUND OR r.patient_id <> p.patient_id OR r.facility_id IS DISTINCT FROM pf THEN
    RAISE EXCEPTION 'Prescription facility linkage is invalid';
  END IF;

  SELECT * INTO so
  FROM public.service_orders
  WHERE id = p.service_order_id
  FOR UPDATE;
  IF NOT FOUND OR so.patient_id <> p.patient_id
    OR so.related_entity_id IS DISTINCT FROM p.prescription_id
    OR so.facility_id IS DISTINCT FROM pf THEN
    RAISE EXCEPTION 'Dispensing service order facility linkage is invalid';
  END IF;

  SELECT * INTO i
  FROM public.pharmacy_inventory
  WHERE id = p.inventory_id AND facility_id = pf
  FOR UPDATE;
  IF NOT FOUND OR NOT i.active
    OR (i.expiry_date IS NOT NULL AND i.expiry_date < CURRENT_DATE)
    OR i.stock_quantity < p.prepared_quantity THEN
    RAISE EXCEPTION 'Insufficient, expired or unavailable facility stock';
  END IF;
  IF p.status <> 'unpaid' THEN RAISE EXCEPTION 'Dispensing plan is already processed'; END IF;
  IF so.status NOT IN ('released', 'in_progress') THEN
    RAISE EXCEPTION 'Payment has not been received or the pharmacy order has not been released';
  END IF;
  IF p.prepared_quantity IS NULL OR p.prepared_quantity <= 0 THEN
    RAISE EXCEPTION 'Dispensing quantity must be greater than zero';
  END IF;

  UPDATE public.pharmacy_inventory
  SET stock_quantity = stock_quantity - p.prepared_quantity,
      updated_at = pg_catalog.now()
  WHERE id = i.id;

  INSERT INTO public.pharmacy_stock_movements (
    inventory_id, facility_id, movement_type, quantity_delta,
    source_type, source_id, actor_id, reason
  ) VALUES (
    i.id, pf, 'dispense', -p.prepared_quantity,
    'dispensing_plan', p.id, uid, 'Pharmacy dispensing plan confirmed'
  );

  total_quantity := COALESCE(r.computed_quantity, p.prepared_quantity);
  next_dispensed := COALESCE(r.dispensed_quantity, 0) + p.prepared_quantity;

  UPDATE public.pharmacy_dispensing_plans
  SET status = 'dispensed', dispensed_by = uid,
      dispensed_at = pg_catalog.now(), updated_at = pg_catalog.now()
  WHERE id = p.id;

  UPDATE public.prescriptions
  SET dispensed_quantity = next_dispensed,
      status = CASE WHEN next_dispensed >= total_quantity THEN 'dispensed' ELSE 'pending' END,
      dispensed_by = CASE WHEN next_dispensed >= total_quantity THEN uid ELSE NULL END,
      dispensed_at = CASE WHEN next_dispensed >= total_quantity THEN pg_catalog.now() ELSE NULL END,
      updated_at = pg_catalog.now()
  WHERE id = r.id AND status IN ('pending', 'paid');

  UPDATE public.service_orders
  SET status = 'completed',
      completed_at = COALESCE(completed_at, pg_catalog.now()),
      updated_at = pg_catalog.now()
  WHERE id = so.id AND status IN ('released', 'in_progress');

  RETURN pg_catalog.jsonb_build_object(
    'plan_id', p.id,
    'status', 'dispensed',
    'dispensed_quantity', next_dispensed,
    'remaining_quantity', GREATEST(total_quantity - next_dispensed, 0),
    'patient_charge', p.patient_charge,
    'nhis_claim_amount', p.nhis_claim_amount,
    'dispensed_by', uid
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.confirm_pharmacy_pos_sale(_sale_id uuid)
RETURNS public.pharmacy_pos_sales
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  result public.pharmacy_pos_sales;
  item public.pharmacy_inventory;
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid, 'admin')
    OR public.has_role(uid, 'it_admin')
    OR public.has_role(uid, 'pharmacist')
  ) THEN
    RAISE EXCEPTION 'Pharmacist role required';
  END IF;

  SELECT * INTO result
  FROM public.pharmacy_pos_sales
  WHERE id = _sale_id AND facility_id = fid
  FOR UPDATE;
  IF NOT FOUND OR result.status <> 'awaiting_payment' THEN
    RAISE EXCEPTION 'POS sale is not awaiting payment in the active facility';
  END IF;
  IF result.service_order_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.service_orders
    WHERE id = result.service_order_id
      AND facility_id = fid
      AND status IN ('released', 'in_progress')
  ) THEN
    RAISE EXCEPTION 'Payment has not been received or the order is not released';
  END IF;

  SELECT * INTO item
  FROM public.pharmacy_inventory
  WHERE id = result.inventory_id AND facility_id = fid
  FOR UPDATE;
  IF NOT FOUND OR NOT item.active
    OR (item.expiry_date IS NOT NULL AND item.expiry_date < CURRENT_DATE)
    OR item.stock_quantity < result.quantity THEN
    RAISE EXCEPTION 'Insufficient, expired or unavailable stock at dispensing time';
  END IF;
  IF result.quantity IS NULL OR result.quantity <= 0 THEN
    RAISE EXCEPTION 'POS sale quantity must be greater than zero';
  END IF;

  UPDATE public.pharmacy_inventory
  SET stock_quantity = stock_quantity - result.quantity,
      updated_at = pg_catalog.now()
  WHERE id = item.id;

  INSERT INTO public.pharmacy_stock_movements (
    inventory_id, facility_id, movement_type, quantity_delta,
    source_type, source_id, actor_id, reason
  ) VALUES (
    item.id, fid, 'pos_sale', -result.quantity,
    'pos_sale', result.id, uid, 'Pharmacy POS sale dispensed'
  );

  UPDATE public.pharmacy_pos_sales
  SET status = 'dispensed', dispensed_by = uid, dispensed_at = pg_catalog.now()
  WHERE id = result.id
  RETURNING * INTO result;

  RETURN result;
END;
$function$;

REVOKE ALL ON FUNCTION public.confirm_pharmacy_dispense(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_pharmacy_dispense(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.confirm_pharmacy_pos_sale(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_pharmacy_pos_sale(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
