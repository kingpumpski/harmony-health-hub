BEGIN;

SELECT plan(12);

SELECT ok(
  to_regprocedure('public.create_pharmacy_inventory_item(text,text,text,text,text,text,text,date,integer,integer,numeric,text)') IS NOT NULL,
  'inventory creation RPC keeps its existing signature'
);
SELECT ok(
  to_regprocedure('public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text)') IS NOT NULL,
  'inventory update RPC keeps its existing signature'
);

SELECT ok(
  (SELECT prosecdef AND proconfig @> ARRAY['search_path=""']
   FROM pg_proc WHERE oid = 'public.create_pharmacy_inventory_item(text,text,text,text,text,text,text,date,integer,integer,numeric,text)'::regprocedure),
  'inventory creation remains SECURITY DEFINER with empty search_path'
);
SELECT ok(
  (SELECT prosecdef AND proconfig @> ARRAY['search_path=""']
   FROM pg_proc WHERE oid = 'public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text)'::regprocedure),
  'inventory update remains SECURITY DEFINER with empty search_path'
);

SELECT ok(
  NOT has_function_privilege('anon', 'public.create_pharmacy_inventory_item(text,text,text,text,text,text,text,date,integer,integer,numeric,text)', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.create_pharmacy_inventory_item(text,text,text,text,text,text,text,date,integer,integer,numeric,text)', 'EXECUTE'),
  'inventory creation remains authenticated-only'
);
SELECT ok(
  NOT has_function_privilege('anon', 'public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text)', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text)', 'EXECUTE'),
  'inventory update remains authenticated-only'
);

SELECT ok(
  pg_get_functiondef('public.create_pharmacy_inventory_item(text,text,text,text,text,text,text,date,integer,integer,numeric,text)'::regprocedure)
    LIKE '%COALESCE(_stock_quantity, 0) <> 0%',
  'inventory creation rejects non-zero initial stock'
);
SELECT ok(
  pg_get_functiondef('public.create_pharmacy_inventory_item(text,text,text,text,text,text,text,date,integer,integer,numeric,text)'::regprocedure)
    LIKE '%_expiry_date, 0, COALESCE(_reorder_level, 0)%',
  'inventory creation inserts zero stock'
);
SELECT ok(
  pg_get_functiondef('public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text)'::regprocedure)
    LIKE '%FOR UPDATE%',
  'inventory update locks the current facility stock row'
);
SELECT ok(
  pg_get_functiondef('public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text)'::regprocedure)
    LIKE '%_stock_quantity IS DISTINCT FROM r.stock_quantity%',
  'inventory update rejects stock quantity changes'
);
SELECT ok(
  pg_get_functiondef('public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text)'::regprocedure)
    NOT LIKE '%stock_quantity = COALESCE(_stock_quantity%',
  'inventory metadata update does not assign stock_quantity'
);
SELECT ok(
  pg_get_functiondef('public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text)'::regprocedure)
    LIKE '%WHERE id = _item_id AND facility_id = v_facility AND active%',
  'inventory metadata update remains facility-bound'
);

SELECT * FROM finish();
ROLLBACK;
