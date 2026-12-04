-- Permit cancellation only before a Goods Receipt posts stock.
-- Posted receipts remain immutable in their stock lineage and require a future
-- compensating reversal workflow rather than cancellation or deletion.

ALTER TABLE public.pharmacy_goods_receipts
  ADD COLUMN IF NOT EXISTS cancelled_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS cancelled_at timestamptz,
  ADD COLUMN IF NOT EXISTS cancellation_reason text;

CREATE OR REPLACE FUNCTION public.cancel_pharmacy_goods_receipt(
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
    RAISE EXCEPTION 'A cancellation reason of at least ten characters is required';
  END IF;

  SELECT * INTO receipt
  FROM public.pharmacy_goods_receipts
  WHERE id = _receipt_id
  FOR UPDATE;
  IF NOT FOUND OR receipt.facility_id IS DISTINCT FROM fid THEN
    RAISE EXCEPTION 'Goods Receipt is not available in the active facility';
  END IF;
  IF receipt.status <> 'pending' OR receipt.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only a pending, unposted Goods Receipt can be cancelled';
  END IF;

  UPDATE public.pharmacy_goods_receipts
  SET status = 'cancelled',
      cancelled_by = uid,
      cancelled_at = pg_catalog.now(),
      cancellation_reason = pg_catalog.btrim(_reason),
      reviewed_by = uid,
      reviewed_at = pg_catalog.now()
  WHERE id = receipt.id
  RETURNING * INTO receipt;

  RETURN receipt;
END;
$function$;

REVOKE ALL ON FUNCTION public.cancel_pharmacy_goods_receipt(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_pharmacy_goods_receipt(uuid, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
