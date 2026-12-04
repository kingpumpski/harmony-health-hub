BEGIN;
SELECT plan(11);

SELECT ok(
  to_regprocedure('public.get_pharmacy_stock_card(uuid,timestamp with time zone,timestamp with time zone,integer,integer)') IS NOT NULL,
  'stock card RPC exists with stable signature'
);
SELECT ok(
  (SELECT prosecdef FROM pg_proc WHERE oid='public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure),
  'stock card RPC is SECURITY DEFINER'
);
SELECT ok(
  (SELECT provolatile='s' FROM pg_proc WHERE oid='public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure),
  'stock card RPC is declared STABLE'
);
SELECT ok(
  (SELECT proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid='public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure),
  'stock card RPC pins an empty search_path'
);
SELECT ok(
  has_function_privilege('authenticated','public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)','EXECUTE'),
  'authenticated role can execute the stock card RPC'
);
SELECT ok(
  NOT has_function_privilege('anon','public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM aclexplode((SELECT proacl FROM pg_proc WHERE oid='public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure)) a
    WHERE a.grantee=0 AND a.privilege_type='EXECUTE'
  ),
  'anonymous and PUBLIC cannot execute the stock card RPC'
);
SELECT ok(
  pg_get_functiondef('public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure)
    LIKE '%public.has_role(uid, ''pharmacist'')%',
  'stock card RPC checks pharmacy role'
);
SELECT ok(
  pg_get_functiondef('public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure)
    LIKE '%public.current_user_facility_id()%'
  AND pg_get_functiondef('public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure)
    LIKE '%public.has_facility_access(uid, active_facility)%',
  'stock card RPC is scoped to the authorized active facility'
);
SELECT ok(
  pg_get_functiondef('public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure)
    LIKE '%item_facility IS DISTINCT FROM active_facility%',
  'stock card RPC rejects inventory outside the active facility'
);
SELECT ok(
  pg_get_functiondef('public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure)
    LIKE '%_limit > 100%' AND pg_get_functiondef('public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure)
    LIKE '%_offset > 10000%',
  'stock card RPC bounds pagination'
);
SELECT ok(
  pg_get_functiondef('public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure)
    LIKE '%sum(sm.quantity_delta::bigint) OVER%'
  AND pg_get_functiondef('public.get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)'::regprocedure)
    LIKE '%m.created_at >= _from%',
  'stock card RPC returns running balance and supports date filtering'
);

SELECT * FROM finish();
ROLLBACK;
