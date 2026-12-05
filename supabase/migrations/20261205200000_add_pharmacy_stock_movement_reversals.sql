-- Controlled compensating reversals for posted Goods Receipts and stock-control
-- movements. Original ledger rows remain immutable; the reversal is a new row.
BEGIN;

ALTER TABLE public.pharmacy_stock_movements
  ADD COLUMN IF NOT EXISTS reverses_movement_id uuid
    REFERENCES public.pharmacy_stock_movements(id) ON DELETE RESTRICT;

CREATE UNIQUE INDEX IF NOT EXISTS pharmacy_stock_movements_one_reversal_uidx
  ON public.pharmacy_stock_movements (reverses_movement_id)
  WHERE reverses_movement_id IS NOT NULL;

CREATE TABLE public.pharmacy_stock_reversal_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id uuid NOT NULL REFERENCES public.healthcare_facilities(id) ON DELETE RESTRICT,
  inventory_id uuid NOT NULL REFERENCES public.pharmacy_inventory(id) ON DELETE RESTRICT,
  original_movement_id uuid NOT NULL REFERENCES public.pharmacy_stock_movements(id) ON DELETE RESTRICT,
  quantity_delta integer NOT NULL CHECK (quantity_delta <> 0),
  reason text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(reason)) >= 10),
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending','approved','rejected')),
  requested_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  requested_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at timestamptz,
  rejection_reason text,
  posted_movement_id uuid REFERENCES public.pharmacy_stock_movements(id) ON DELETE RESTRICT,
  CONSTRAINT pharmacy_stock_reversal_posting_state_check
    CHECK ((status = 'approved' AND posted_movement_id IS NOT NULL AND reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
      OR (status <> 'approved' AND posted_movement_id IS NULL)),
  CONSTRAINT pharmacy_stock_reversal_rejection_reason_check
    CHECK (status <> 'rejected' OR pg_catalog.length(pg_catalog.btrim(COALESCE(rejection_reason,''))) >= 10)
);

CREATE UNIQUE INDEX pharmacy_stock_reversal_active_original_uidx
  ON public.pharmacy_stock_reversal_requests(original_movement_id)
  WHERE status IN ('pending','approved');
CREATE UNIQUE INDEX pharmacy_stock_reversal_posted_movement_uidx
  ON public.pharmacy_stock_reversal_requests(posted_movement_id)
  WHERE posted_movement_id IS NOT NULL;
CREATE INDEX pharmacy_stock_reversal_facility_requested_idx
  ON public.pharmacy_stock_reversal_requests(facility_id, requested_at DESC);

ALTER TABLE public.pharmacy_stock_reversal_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public.pharmacy_stock_reversal_requests
  FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.create_pharmacy_stock_reversal_request(
  _original_movement_id uuid,
  _reason text
) RETURNS public.pharmacy_stock_reversal_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
  original public.pharmacy_stock_movements;
  item public.pharmacy_inventory;
  result public.pharmacy_stock_reversal_requests;
  source_is_posted boolean := false;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF _original_movement_id IS NULL
    OR pg_catalog.length(pg_catalog.btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'Select a posted movement and provide a reason of at least ten characters';
  END IF;

  SELECT * INTO original
  FROM public.pharmacy_stock_movements
  WHERE id = _original_movement_id
  FOR SHARE;
  IF NOT FOUND OR original.facility_id IS DISTINCT FROM fid THEN
    RAISE EXCEPTION 'Original movement is not available in the active facility';
  END IF;
  IF original.movement_type NOT IN ('goods_receipt','adjustment','wastage','expiry')
    OR original.source_type NOT IN ('goods_receipt','stock_control_request')
    OR original.movement_type = 'reversal'
    OR original.reverses_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only posted Goods Receipts and stock-control movements can be reversed';
  END IF;

  IF original.source_type = 'goods_receipt' THEN
    SELECT EXISTS (
      SELECT 1 FROM public.pharmacy_goods_receipts gr
      WHERE gr.id = original.source_id
        AND gr.facility_id = fid
        AND gr.status = 'approved'
        AND gr.posted_movement_id = original.id
    ) INTO source_is_posted;
  ELSIF original.source_type = 'stock_control_request' THEN
    SELECT EXISTS (
      SELECT 1 FROM public.pharmacy_stock_control_requests sr
      WHERE sr.id = original.source_id
        AND sr.facility_id = fid
        AND sr.status = 'approved'
        AND sr.posted_movement_id = original.id
    ) INTO source_is_posted;
  END IF;
  IF NOT source_is_posted THEN
    RAISE EXCEPTION 'Original source record is not verified as posted';
  END IF;

  SELECT * INTO item
  FROM public.pharmacy_inventory
  WHERE id = original.inventory_id AND facility_id = fid
  FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Original inventory batch is unavailable'; END IF;
  IF EXISTS (
    SELECT 1 FROM public.pharmacy_stock_movements m
    WHERE m.reverses_movement_id = original.id
  ) THEN RAISE EXCEPTION 'Original movement has already been reversed'; END IF;

  INSERT INTO public.pharmacy_stock_reversal_requests(
    facility_id, inventory_id, original_movement_id, quantity_delta,
    reason, requested_by
  ) VALUES (
    fid, original.inventory_id, original.id, -original.quantity_delta,
    pg_catalog.btrim(_reason), uid
  ) RETURNING * INTO result;
  RETURN result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.approve_pharmacy_stock_reversal_request(
  _request_id uuid
) RETURNS public.pharmacy_stock_reversal_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
  req public.pharmacy_stock_reversal_requests;
  original public.pharmacy_stock_movements;
  item public.pharmacy_inventory;
  movement_id uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;

  SELECT * INTO req FROM public.pharmacy_stock_reversal_requests
  WHERE id = _request_id FOR UPDATE;
  IF NOT FOUND OR req.facility_id IS DISTINCT FROM fid THEN
    RAISE EXCEPTION 'Reversal request is not available in the active facility';
  END IF;
  IF req.status = 'approved' AND req.posted_movement_id IS NOT NULL THEN RETURN req; END IF;
  IF req.status <> 'pending' OR req.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only a pending, unposted reversal request can be approved';
  END IF;
  IF req.requested_by = uid THEN
    RAISE EXCEPTION 'The reversal requester cannot approve their own request';
  END IF;

  SELECT * INTO original FROM public.pharmacy_stock_movements
  WHERE id = req.original_movement_id FOR UPDATE;
  IF NOT FOUND OR original.inventory_id IS DISTINCT FROM req.inventory_id
    OR original.facility_id IS DISTINCT FROM fid
    OR req.quantity_delta IS DISTINCT FROM -original.quantity_delta THEN
    RAISE EXCEPTION 'Original movement or reversal quantity no longer matches the request';
  END IF;
  IF original.movement_type NOT IN ('goods_receipt','adjustment','wastage','expiry')
    OR original.source_type NOT IN ('goods_receipt','stock_control_request') THEN
    RAISE EXCEPTION 'Original movement type is not eligible for reversal';
  END IF;
  IF EXISTS (SELECT 1 FROM public.pharmacy_stock_movements m
    WHERE m.reverses_movement_id = original.id) THEN
    RAISE EXCEPTION 'Original movement has already been reversed';
  END IF;

  IF original.source_type = 'goods_receipt' AND NOT EXISTS (
    SELECT 1 FROM public.pharmacy_goods_receipts gr
    WHERE gr.id = original.source_id AND gr.facility_id = fid
      AND gr.status = 'approved' AND gr.posted_movement_id = original.id
  ) THEN RAISE EXCEPTION 'Goods Receipt posting lineage is invalid'; END IF;
  IF original.source_type = 'stock_control_request' AND NOT EXISTS (
    SELECT 1 FROM public.pharmacy_stock_control_requests sr
    WHERE sr.id = original.source_id AND sr.facility_id = fid
      AND sr.status = 'approved' AND sr.posted_movement_id = original.id
  ) THEN RAISE EXCEPTION 'Stock-control posting lineage is invalid'; END IF;

  SELECT * INTO item FROM public.pharmacy_inventory
  WHERE id = req.inventory_id AND facility_id = fid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Inventory batch is unavailable in the active facility'; END IF;
  IF item.stock_quantity + req.quantity_delta < 0 THEN
    RAISE EXCEPTION 'Reversal would make stock quantity negative; reconcile the remaining stock first';
  END IF;

  UPDATE public.pharmacy_inventory
  SET stock_quantity = stock_quantity + req.quantity_delta,
      updated_at = pg_catalog.now()
  WHERE id = item.id;

  INSERT INTO public.pharmacy_stock_movements(
    inventory_id, facility_id, movement_type, quantity_delta,
    source_type, source_id, actor_id, reason, reverses_movement_id
  ) VALUES (
    item.id, fid, 'reversal', req.quantity_delta,
    'stock_movement_reversal', original.id, uid,
    pg_catalog.format('Reversal of movement %s: %s', original.id, req.reason),
    original.id
  ) RETURNING id INTO movement_id;

  UPDATE public.pharmacy_stock_reversal_requests
  SET status='approved', reviewed_by=uid, reviewed_at=pg_catalog.now(),
      posted_movement_id=movement_id
  WHERE id=req.id RETURNING * INTO req;
  RETURN req;
END;
$function$;

CREATE OR REPLACE FUNCTION public.reject_pharmacy_stock_reversal_request(
  _request_id uuid,
  _reason text
) RETURNS public.pharmacy_stock_reversal_requests
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
  req public.pharmacy_stock_reversal_requests;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF pg_catalog.length(pg_catalog.btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'A rejection reason of at least ten characters is required';
  END IF;
  SELECT * INTO req FROM public.pharmacy_stock_reversal_requests
  WHERE id=_request_id AND facility_id=fid FOR UPDATE;
  IF NOT FOUND OR req.status <> 'pending' OR req.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only a pending, unposted reversal request can be rejected';
  END IF;
  IF req.requested_by = uid THEN
    RAISE EXCEPTION 'The reversal requester cannot reject their own request';
  END IF;
  UPDATE public.pharmacy_stock_reversal_requests
  SET status='rejected', rejection_reason=pg_catalog.btrim(_reason),
      reviewed_by=uid, reviewed_at=pg_catalog.now()
  WHERE id=req.id RETURNING * INTO req;
  RETURN req;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_pharmacy_stock_reversal_requests(
  _limit integer DEFAULT 100
) RETURNS SETOF public.pharmacy_stock_reversal_requests
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE uid uuid := auth.uid(); fid uuid := public.current_user_facility_id();
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF _limit IS NULL OR _limit < 1 OR _limit > 200 THEN
    RAISE EXCEPTION 'Page size must be between 1 and 200';
  END IF;
  RETURN QUERY SELECT r.* FROM public.pharmacy_stock_reversal_requests r
  WHERE r.facility_id=fid ORDER BY r.requested_at DESC,r.id DESC LIMIT _limit;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_pharmacy_stock_reversal_request(uuid,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.approve_pharmacy_stock_reversal_request(uuid) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.reject_pharmacy_stock_reversal_request(uuid,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.get_pharmacy_stock_reversal_requests(integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_pharmacy_stock_reversal_request(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.approve_pharmacy_stock_reversal_request(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.reject_pharmacy_stock_reversal_request(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_pharmacy_stock_reversal_requests(integer) TO authenticated;

NOTIFY pgrst, 'reload schema';

COMMIT;
