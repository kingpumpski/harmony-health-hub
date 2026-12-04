-- Maker-checker stock control requests. Stock changes only on independent approval.
CREATE TABLE public.pharmacy_stock_control_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id uuid NOT NULL REFERENCES public.healthcare_facilities(id) ON DELETE RESTRICT,
  inventory_id uuid NOT NULL REFERENCES public.pharmacy_inventory(id) ON DELETE RESTRICT,
  request_type text NOT NULL CHECK (request_type IN ('adjustment','wastage','expiry')),
  quantity_delta integer NOT NULL CHECK (quantity_delta <> 0),
  reason text NOT NULL CHECK (length(btrim(reason)) >= 10),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
  requested_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  requested_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at timestamptz,
  rejection_reason text,
  posted_movement_id uuid REFERENCES public.pharmacy_stock_movements(id) ON DELETE RESTRICT,
  CONSTRAINT pharmacy_stock_control_writeoff_negative_check
    CHECK (request_type = 'adjustment' OR quantity_delta < 0),
  CONSTRAINT pharmacy_stock_control_rejection_reason_check
    CHECK (status <> 'rejected' OR length(btrim(COALESCE(rejection_reason,''))) >= 10)
);
CREATE UNIQUE INDEX pharmacy_stock_control_posted_movement_uidx
  ON public.pharmacy_stock_control_requests(posted_movement_id)
  WHERE posted_movement_id IS NOT NULL;
CREATE INDEX pharmacy_stock_control_facility_requested_idx
  ON public.pharmacy_stock_control_requests(facility_id, requested_at DESC);
ALTER TABLE public.pharmacy_stock_control_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public.pharmacy_stock_control_requests
  FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.create_pharmacy_stock_control_request(
  _inventory_id uuid, _request_type text, _quantity_delta integer, _reason text
) RETURNS public.pharmacy_stock_control_requests
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
  item public.pharmacy_inventory;
  result public.pharmacy_stock_control_requests;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF _request_type NOT IN ('adjustment','wastage','expiry')
    OR _quantity_delta IS NULL OR _quantity_delta = 0
    OR pg_catalog.length(pg_catalog.btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'Provide a valid stock-control type, non-zero quantity delta and reason of at least ten characters';
  END IF;
  IF _request_type IN ('wastage','expiry') AND _quantity_delta >= 0 THEN
    RAISE EXCEPTION 'Wastage and expiry write-offs must reduce stock';
  END IF;
  SELECT * INTO item FROM public.pharmacy_inventory
  WHERE id = _inventory_id AND facility_id = fid FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Inventory item is not available in the active facility'; END IF;
  IF _request_type = 'expiry' AND (item.expiry_date IS NULL OR item.expiry_date >= CURRENT_DATE) THEN
    RAISE EXCEPTION 'Expiry write-off requires a batch whose expiry date has passed';
  END IF;
  IF _quantity_delta > 0 AND (
    NOT item.active OR (item.expiry_date IS NOT NULL AND item.expiry_date < CURRENT_DATE)
  ) THEN
    RAISE EXCEPTION 'Positive stock adjustments require an active, non-expired inventory batch';
  END IF;
  INSERT INTO public.pharmacy_stock_control_requests(
    facility_id,inventory_id,request_type,quantity_delta,reason,requested_by
  ) VALUES (fid,item.id,_request_type,_quantity_delta,pg_catalog.btrim(_reason),uid)
  RETURNING * INTO result;
  RETURN result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.approve_pharmacy_stock_control_request(_request_id uuid)
RETURNS public.pharmacy_stock_control_requests
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
  req public.pharmacy_stock_control_requests;
  item public.pharmacy_inventory;
  movement_type text;
  movement_id uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  SELECT * INTO req FROM public.pharmacy_stock_control_requests
  WHERE id = _request_id FOR UPDATE;
  IF NOT FOUND OR req.facility_id IS DISTINCT FROM fid THEN
    RAISE EXCEPTION 'Stock-control request is not available in the active facility';
  END IF;
  IF req.status = 'approved' AND req.posted_movement_id IS NOT NULL THEN RETURN req; END IF;
  IF req.status <> 'pending' OR req.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only a pending, unposted request can be approved';
  END IF;
  IF req.requested_by = uid THEN
    RAISE EXCEPTION 'The request creator cannot approve their own stock-control request';
  END IF;
  SELECT * INTO item FROM public.pharmacy_inventory
  WHERE id = req.inventory_id AND facility_id = fid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Inventory item is not available in the active facility'; END IF;
  IF item.stock_quantity + req.quantity_delta < 0 THEN
    RAISE EXCEPTION 'Stock-control request would make inventory quantity negative';
  END IF;
  IF req.request_type = 'expiry' AND (item.expiry_date IS NULL OR item.expiry_date >= CURRENT_DATE) THEN
    RAISE EXCEPTION 'Expiry write-off requires an expired inventory batch';
  END IF;
  IF req.quantity_delta > 0 AND (
    NOT item.active OR (item.expiry_date IS NOT NULL AND item.expiry_date < CURRENT_DATE)
  ) THEN
    RAISE EXCEPTION 'Positive stock adjustments require an active, non-expired inventory batch';
  END IF;
  movement_type := CASE req.request_type WHEN 'adjustment' THEN 'adjustment'
    WHEN 'wastage' THEN 'wastage' ELSE 'expiry' END;
  UPDATE public.pharmacy_inventory
  SET stock_quantity = stock_quantity + req.quantity_delta,
      updated_at = pg_catalog.now()
  WHERE id = item.id;
  INSERT INTO public.pharmacy_stock_movements(
    inventory_id,facility_id,movement_type,quantity_delta,
    source_type,source_id,actor_id,reason
  ) VALUES (
    item.id,fid,movement_type,req.quantity_delta,
    'stock_control_request',req.id,uid,req.reason
  ) RETURNING id INTO movement_id;
  UPDATE public.pharmacy_stock_control_requests
  SET status='approved',reviewed_by=uid,reviewed_at=pg_catalog.now(),
      posted_movement_id=movement_id
  WHERE id=req.id RETURNING * INTO req;
  RETURN req;
END;
$function$;

CREATE OR REPLACE FUNCTION public.reject_pharmacy_stock_control_request(
  _request_id uuid, _reason text
) RETURNS public.pharmacy_stock_control_requests
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid := public.current_user_facility_id();
  req public.pharmacy_stock_control_requests;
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
  SELECT * INTO req FROM public.pharmacy_stock_control_requests
  WHERE id=_request_id AND facility_id=fid FOR UPDATE;
  IF NOT FOUND OR req.status <> 'pending' OR req.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only a pending, unposted request can be rejected';
  END IF;
  IF req.requested_by = uid THEN
    RAISE EXCEPTION 'The request creator cannot reject their own stock-control request';
  END IF;
  UPDATE public.pharmacy_stock_control_requests
  SET status='rejected',rejection_reason=pg_catalog.btrim(_reason),
      reviewed_by=uid,reviewed_at=pg_catalog.now()
  WHERE id=req.id RETURNING * INTO req;
  RETURN req;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_pharmacy_stock_control_requests(_limit integer DEFAULT 100)
RETURNS SETOF public.pharmacy_stock_control_requests
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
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
  RETURN QUERY SELECT r.* FROM public.pharmacy_stock_control_requests r
  WHERE r.facility_id=fid ORDER BY r.requested_at DESC,r.id DESC LIMIT _limit;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_pharmacy_stock_control_request(uuid,text,integer,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.approve_pharmacy_stock_control_request(uuid) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.reject_pharmacy_stock_control_request(uuid,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.get_pharmacy_stock_control_requests(integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_pharmacy_stock_control_request(uuid,text,integer,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.approve_pharmacy_stock_control_request(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.reject_pharmacy_stock_control_request(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_pharmacy_stock_control_requests(integer) TO authenticated;
NOTIFY pgrst,'reload schema';
