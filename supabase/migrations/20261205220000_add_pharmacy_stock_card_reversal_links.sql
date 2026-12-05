-- Expose explicit original-to-compensating movement links without changing
-- the already-published stock-card RPC return type.
BEGIN;

CREATE OR REPLACE FUNCTION public.get_pharmacy_stock_card_with_reversal_links(
  _inventory_id uuid,
  _from timestamptz DEFAULT NULL,
  _to timestamptz DEFAULT NULL,
  _limit integer DEFAULT 50,
  _offset integer DEFAULT 0
)
RETURNS TABLE (
  movement_id uuid,
  movement_type text,
  quantity_delta integer,
  source_type text,
  source_id uuid,
  actor_id uuid,
  reason text,
  occurred_at timestamptz,
  balance_after bigint,
  reverses_movement_id uuid,
  reversed_by_movement_id uuid
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  active_facility uuid;
  item_facility uuid;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  IF NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF _inventory_id IS NULL THEN RAISE EXCEPTION 'Inventory item is required'; END IF;
  IF _limit IS NULL OR _limit < 1 OR _limit > 100
    OR _offset IS NULL OR _offset < 0 OR _offset > 10000 THEN
    RAISE EXCEPTION 'Invalid stock card pagination';
  END IF;
  IF _from IS NOT NULL AND _to IS NOT NULL AND _from >= _to THEN
    RAISE EXCEPTION 'Stock card date range must have an exclusive end after its start';
  END IF;

  IF public.hms_current_user_is_test_user() THEN
    active_facility := public.hms_test_facility_id();
  ELSE
    active_facility := public.current_user_facility_id();
  END IF;
  IF active_facility IS NULL OR NOT public.has_facility_access(uid,active_facility) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;

  SELECT i.facility_id INTO item_facility
  FROM public.pharmacy_inventory i WHERE i.id = _inventory_id;
  IF NOT FOUND OR item_facility IS NULL OR item_facility IS DISTINCT FROM active_facility THEN
    RAISE EXCEPTION 'Inventory item is not available in the active facility';
  END IF;

  RETURN QUERY
  WITH movement_rows AS (
    SELECT sm.id, sm.movement_type, sm.quantity_delta, sm.source_type,
      sm.source_id, sm.actor_id, sm.reason, sm.created_at,
      sm.reverses_movement_id,
      (SELECT reversal.id FROM public.pharmacy_stock_movements reversal
       WHERE reversal.reverses_movement_id = sm.id LIMIT 1) AS reversed_by_movement_id,
      pg_catalog.sum(sm.quantity_delta::bigint) OVER (
        ORDER BY sm.created_at, sm.id
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
      ) AS running_balance
    FROM public.pharmacy_stock_movements sm
    WHERE sm.inventory_id = _inventory_id
  )
  SELECT m.id,m.movement_type,m.quantity_delta,m.source_type,m.source_id,
    m.actor_id,m.reason,m.created_at,m.running_balance,
    m.reverses_movement_id,m.reversed_by_movement_id
  FROM movement_rows m
  WHERE (_from IS NULL OR m.created_at >= _from)
    AND (_to IS NULL OR m.created_at < _to)
  ORDER BY m.created_at DESC,m.id DESC
  LIMIT _limit OFFSET _offset;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_pharmacy_stock_card_with_reversal_links(uuid,timestamptz,timestamptz,integer,integer)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_pharmacy_stock_card_with_reversal_links(uuid,timestamptz,timestamptz,integer,integer)
  TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
