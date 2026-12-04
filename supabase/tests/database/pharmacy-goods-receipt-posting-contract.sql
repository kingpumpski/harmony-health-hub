BEGIN;
SELECT plan(20);

SELECT ok(
  EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='pharmacy_goods_receipts' AND column_name='facility_id'),
  'Goods Receipts have facility attribution'
);
SELECT ok(
  EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='pharmacy_goods_receipts' AND column_name='posted_movement_id'),
  'Goods Receipts link to their posted stock movement'
);
SELECT ok(
  NOT has_table_privilege('anon','public.pharmacy_goods_receipts','SELECT')
  AND NOT has_table_privilege('anon','public.pharmacy_goods_receipts','INSERT')
  AND NOT has_table_privilege('anon','public.pharmacy_goods_receipts','UPDATE')
  AND NOT has_table_privilege('anon','public.pharmacy_goods_receipts','DELETE'),
  'anonymous role has no direct Goods Receipt access'
);
SELECT ok(
  NOT has_table_privilege('authenticated','public.pharmacy_goods_receipts','SELECT')
  AND NOT has_table_privilege('authenticated','public.pharmacy_goods_receipts','INSERT')
  AND NOT has_table_privilege('authenticated','public.pharmacy_goods_receipts','UPDATE')
  AND NOT has_table_privilege('authenticated','public.pharmacy_goods_receipts','DELETE'),
  'authenticated role uses RPCs instead of direct Goods Receipt table access'
);

SELECT ok(
  (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid='public.create_pharmacy_goods_receipt(uuid,integer,numeric,text,text)'::regprocedure),
  'Goods Receipt creation is SECURITY DEFINER with empty search_path'
);
SELECT ok(
  (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid='public.approve_pharmacy_goods_receipt(uuid)'::regprocedure),
  'Goods Receipt approval is SECURITY DEFINER with empty search_path'
);
SELECT ok(
  (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid='public.reject_pharmacy_goods_receipt(uuid,text)'::regprocedure),
  'Goods Receipt rejection is SECURITY DEFINER with empty search_path'
);
SELECT ok(
  (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid='public.get_pharmacy_goods_receipts(integer)'::regprocedure),
  'Goods Receipt read is SECURITY DEFINER with empty search_path'
);

SELECT ok(
  has_function_privilege('authenticated','public.create_pharmacy_goods_receipt(uuid,integer,numeric,text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_pharmacy_goods_receipt(uuid,integer,numeric,text,text)','EXECUTE'),
  'Goods Receipt creation is authenticated-only'
);
SELECT ok(
  has_function_privilege('authenticated','public.approve_pharmacy_goods_receipt(uuid)','EXECUTE')
  AND NOT has_function_privilege('anon','public.approve_pharmacy_goods_receipt(uuid)','EXECUTE'),
  'Goods Receipt approval is authenticated-only'
);
SELECT ok(
  has_function_privilege('authenticated','public.reject_pharmacy_goods_receipt(uuid,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.reject_pharmacy_goods_receipt(uuid,text)','EXECUTE'),
  'Goods Receipt rejection is authenticated-only'
);
SELECT ok(
  has_function_privilege('authenticated','public.get_pharmacy_goods_receipts(integer)','EXECUTE')
  AND NOT has_function_privilege('anon','public.get_pharmacy_goods_receipts(integer)','EXECUTE'),
  'Goods Receipt read is authenticated-only'
);

SELECT ok(
  pg_get_functiondef('public.approve_pharmacy_goods_receipt(uuid)'::regprocedure)
    LIKE '%FOR UPDATE%'
  AND pg_get_functiondef('public.approve_pharmacy_goods_receipt(uuid)'::regprocedure)
    LIKE '%receipt.status = ''approved'' AND receipt.posted_movement_id IS NOT NULL%',
  'Goods Receipt approval locks rows and is idempotent on an already posted receipt'
);
SELECT ok(
  pg_get_functiondef('public.approve_pharmacy_goods_receipt(uuid)'::regprocedure)
    LIKE '%UPDATE public.pharmacy_inventory%'
  AND pg_get_functiondef('public.approve_pharmacy_goods_receipt(uuid)'::regprocedure)
    LIKE '%INSERT INTO public.pharmacy_stock_movements%'
  AND pg_get_functiondef('public.approve_pharmacy_goods_receipt(uuid)'::regprocedure)
    LIKE '%posted_movement_id = movement_id%',
  'Goods Receipt stock projection, movement ledger and receipt state post atomically'
);
SELECT ok(
  pg_get_functiondef('public.create_pharmacy_goods_receipt(uuid,integer,numeric,text,text)'::regprocedure)
    LIKE '%''pending''%'
  AND pg_get_functiondef('public.create_pharmacy_goods_receipt(uuid,integer,numeric,text,text)'::regprocedure)
    NOT LIKE '%UPDATE public.pharmacy_inventory%',
  'Goods Receipt creation is pending-only and does not change stock'
);
SELECT ok(
  pg_get_functiondef('public.reject_pharmacy_goods_receipt(uuid,text)'::regprocedure)
    LIKE '%A rejection reason of at least ten characters is required%'
  AND pg_get_functiondef('public.reject_pharmacy_goods_receipt(uuid,text)'::regprocedure)
    NOT LIKE '%UPDATE public.pharmacy_inventory%',
  'Goods Receipt rejection requires a reason and never posts stock'
);
SELECT ok(
  pg_get_functiondef('public.get_pharmacy_goods_receipts(integer)'::regprocedure)
    LIKE '%WHERE gr.facility_id = fid%'
  AND pg_get_functiondef('public.get_pharmacy_goods_receipts(integer)'::regprocedure)
    LIKE '%_limit > 200%',
  'Goods Receipt read is facility-scoped and paginated'
);
SELECT ok(
  EXISTS (SELECT 1 FROM pg_indexes WHERE schemaname='public' AND indexname='pharmacy_goods_receipts_posted_movement_uidx'),
  'a posted stock movement can belong to only one Goods Receipt'
);


SELECT ok(
  pg_get_functiondef('public.approve_pharmacy_goods_receipt(uuid)'::regprocedure)
    LIKE '%receipt.received_by = uid%'
  AND pg_get_functiondef('public.approve_pharmacy_goods_receipt(uuid)'::regprocedure)
    LIKE '%The Goods Receipt creator cannot approve their own receipt%',
  'Goods Receipt approval requires a different user from the creator'
);
SELECT ok(
  pg_get_functiondef('public.create_pharmacy_goods_receipt(uuid,integer,numeric,text,text)'::regprocedure)
    LIKE '%item.expiry_date IS NULL%'
  AND pg_get_functiondef('public.approve_pharmacy_goods_receipt(uuid)'::regprocedure)
    LIKE '%item.expiry_date IS NULL%',
  'Goods Receipt creation and approval require a recorded, non-expired batch expiry'
);
SELECT * FROM finish();
ROLLBACK;
