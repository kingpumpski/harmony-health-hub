BEGIN;

SELECT plan(19);

SELECT ok(
  to_regclass('public.pharmacy_stock_movements') IS NOT NULL,
  'pharmacy stock movement ledger exists'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.pharmacy_stock_movements'::regclass),
  'stock movement ledger has RLS enabled'
);
SELECT ok(
  NOT has_table_privilege('anon', 'public.pharmacy_stock_movements', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.pharmacy_stock_movements', 'INSERT')
  AND NOT has_table_privilege('anon', 'public.pharmacy_stock_movements', 'UPDATE')
  AND NOT has_table_privilege('anon', 'public.pharmacy_stock_movements', 'DELETE'),
  'anonymous role has no direct stock movement access'
);
SELECT ok(
  NOT has_table_privilege('authenticated', 'public.pharmacy_stock_movements', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_stock_movements', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_stock_movements', 'UPDATE')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_stock_movements', 'DELETE'),
  'authenticated role has no direct stock movement access'
);
SELECT ok(
  NOT has_table_privilege('service_role', 'public.pharmacy_stock_movements', 'SELECT')
  AND NOT has_table_privilege('service_role', 'public.pharmacy_stock_movements', 'INSERT')
  AND NOT has_table_privilege('service_role', 'public.pharmacy_stock_movements', 'UPDATE')
  AND NOT has_table_privilege('service_role', 'public.pharmacy_stock_movements', 'DELETE'),
  'service role has no direct stock movement access'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.pharmacy_stock_movements'::regclass
      AND conname='pharmacy_stock_movements_source_inventory_key'
      AND contype='u'
  ),
  'movement source and inventory identity is unique for idempotency'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.pharmacy_stock_movements'::regclass
      AND conname LIKE '%quantity_delta%'
      AND pg_get_constraintdef(oid) LIKE '%quantity_delta <> 0%'
  ),
  'stock movements cannot have a zero quantity delta'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='public.pharmacy_stock_movements'::regclass
      AND tgname='pharmacy_stock_movement_validate_facility'
      AND NOT tgisinternal
  ),
  'movement facility must be validated against its inventory item'
);
SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='public.pharmacy_stock_movements'::regclass
      AND tgname='pharmacy_stock_movement_append_only'
      AND NOT tgisinternal
  ),
  'stock movement update and delete operations are blocked'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM public.pharmacy_inventory i
    LEFT JOIN (
      SELECT inventory_id, SUM(quantity_delta)::integer AS movement_balance
      FROM public.pharmacy_stock_movements
      GROUP BY inventory_id
    ) m ON m.inventory_id=i.id
    WHERE i.stock_quantity <> COALESCE(m.movement_balance, 0)
  ),
  'opening balances and stock issue movements reconcile to the inventory projection'
);

SELECT ok(
  (SELECT prosecdef AND proconfig @> ARRAY['search_path=""']
   FROM pg_proc WHERE oid='public.confirm_pharmacy_dispense(uuid)'::regprocedure),
  'dispense confirmation remains SECURITY DEFINER with empty search_path'
);
SELECT ok(
  (SELECT prosecdef AND proconfig @> ARRAY['search_path=""']
   FROM pg_proc WHERE oid='public.confirm_pharmacy_pos_sale(uuid)'::regprocedure),
  'POS confirmation remains SECURITY DEFINER with empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.confirm_pharmacy_dispense(uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.confirm_pharmacy_dispense(uuid)','EXECUTE'),
  'dispense confirmation remains authenticated-only'
);
SELECT ok(
  has_function_privilege('authenticated','public.confirm_pharmacy_pos_sale(uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.confirm_pharmacy_pos_sale(uuid)','EXECUTE'),
  'POS confirmation remains authenticated-only'
);
SELECT ok(
  pg_get_functiondef('public.confirm_pharmacy_dispense(uuid)'::regprocedure)
    LIKE '%INSERT INTO public.pharmacy_stock_movements%'
  AND pg_get_functiondef('public.confirm_pharmacy_dispense(uuid)'::regprocedure)
    LIKE '%''dispensing_plan'', p.id%',
  'dispense confirmation appends one source-linked movement in its transaction'
);
SELECT ok(
  pg_get_functiondef('public.confirm_pharmacy_pos_sale(uuid)'::regprocedure)
    LIKE '%INSERT INTO public.pharmacy_stock_movements%'
  AND pg_get_functiondef('public.confirm_pharmacy_pos_sale(uuid)'::regprocedure)
    LIKE '%''pos_sale'', result.id%',
  'POS confirmation appends one source-linked movement in its transaction'
);


SELECT ok(
  NOT has_table_privilege('anon', 'public.pharmacy_stock_movements', 'TRUNCATE')
  AND NOT has_table_privilege('anon', 'public.pharmacy_stock_movements', 'TRIGGER')
  AND NOT has_table_privilege('anon', 'public.pharmacy_stock_movements', 'MAINTAIN'),
  'anonymous role has no non-row-level stock movement privileges'
);
SELECT ok(
  NOT has_table_privilege('authenticated', 'public.pharmacy_stock_movements', 'TRUNCATE')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_stock_movements', 'TRIGGER')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_stock_movements', 'MAINTAIN')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_stock_movements', 'REFERENCES'),
  'authenticated role has no non-row-level stock movement privileges'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='public.pharmacy_inventory'::regclass
      AND tgname='pharmacy_inventory_facility_movement_history_guard'
      AND NOT tgisinternal
  )
  AND pg_get_functiondef('private.guard_pharmacy_inventory_facility_after_movements()'::regprocedure)
    LIKE '%stock movement history exists%',
  'inventory facility attribution is immutable after movement history exists'
);
SELECT * FROM finish();
ROLLBACK;
