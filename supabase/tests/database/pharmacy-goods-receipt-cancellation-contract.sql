BEGIN;
SELECT plan(8);

SELECT ok(
  EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='pharmacy_goods_receipts' AND column_name='cancelled_by')
  AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='pharmacy_goods_receipts' AND column_name='cancelled_at')
  AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='pharmacy_goods_receipts' AND column_name='cancellation_reason'),
  'Goods Receipts retain cancellation actor, timestamp and reason'
);
SELECT ok(
  (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid='public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure),
  'Goods Receipt cancellation is SECURITY DEFINER with empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.cancel_pharmacy_goods_receipt(uuid,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.cancel_pharmacy_goods_receipt(uuid,text)','EXECUTE'),
  'Goods Receipt cancellation is authenticated-only'
);
SELECT ok(
  NOT has_table_privilege('authenticated','public.pharmacy_goods_receipts','UPDATE')
  AND NOT has_table_privilege('anon','public.pharmacy_goods_receipts','UPDATE'),
  'cancellation does not restore direct Goods Receipt table updates'
);
SELECT ok(
  pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) LIKE '%FOR UPDATE%'
  AND pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) LIKE '%receipt.status <> ''pending''%'
  AND pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) LIKE '%receipt.posted_movement_id IS NOT NULL%',
  'cancellation locks and accepts only pending, unposted receipts'
);
SELECT ok(
  pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) LIKE '%length(pg_catalog.btrim(COALESCE(_reason, ''''))) < 10%',
  'cancellation requires an auditable reason'
);
SELECT ok(
  pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) LIKE '%SET status = ''cancelled''%'
  AND pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) LIKE '%cancelled_by = uid%'
  AND pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) LIKE '%cancellation_reason = pg_catalog.btrim(_reason)%',
  'cancellation records state, actor, time and reason'
);
SELECT ok(
  pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) NOT LIKE '%UPDATE public.pharmacy_inventory%'
  AND pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) NOT LIKE '%DELETE FROM public.pharmacy_stock_movements%'
  AND pg_get_functiondef('public.cancel_pharmacy_goods_receipt(uuid,text)'::regprocedure) NOT LIKE '%INSERT INTO public.pharmacy_stock_movements%',
  'cancellation never changes stock or alters the immutable movement ledger'
);
SELECT * FROM finish();
ROLLBACK;
