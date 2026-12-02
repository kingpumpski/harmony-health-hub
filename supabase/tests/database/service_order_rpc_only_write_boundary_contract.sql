BEGIN;
SELECT plan(5);

SELECT ok(
  pg_catalog.to_regclass('public.service_orders') IS NOT NULL,
  'canonical service_orders table exists'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'service_orders'
      AND policyname = 'service_orders_release'
  ),
  'legacy direct service-order release UPDATE policy is absent'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'service_orders'
      AND cmd IN ('UPDATE', 'ALL')
      AND ('authenticated' = ANY(roles) OR 'public' = ANY(roles))
  ),
  'authenticated users have no direct UPDATE/ALL RLS policy on service_orders'
);

SELECT ok(
  NOT pg_catalog.has_table_privilege('authenticated', 'public.service_orders', 'UPDATE'),
  'authenticated role has no table-level UPDATE privilege on service_orders'
);

SELECT ok(
  pg_catalog.to_regprocedure('public.release_service_order(uuid,text)') IS NOT NULL
  AND pg_catalog.to_regprocedure('public.mark_service_order_in_progress(uuid)') IS NOT NULL
  AND pg_catalog.to_regprocedure('public.complete_service_order(uuid)') IS NOT NULL,
  'service-order lifecycle remains available through the authoritative RPC workflow'
);

SELECT * FROM finish();
ROLLBACK;
