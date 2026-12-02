BEGIN;

SELECT plan(15);

-- Anonymous clients receive no direct table privileges on these workflow tables.
SELECT ok(
  NOT (
    has_table_privilege('anon', 'public.pharmacy_dispensing_plans', 'SELECT')
    OR has_table_privilege('anon', 'public.pharmacy_dispensing_plans', 'INSERT')
    OR has_table_privilege('anon', 'public.pharmacy_dispensing_plans', 'UPDATE')
    OR has_table_privilege('anon', 'public.pharmacy_dispensing_plans', 'DELETE')
    OR has_table_privilege('anon', 'public.pharmacy_dispensing_plans', 'TRUNCATE')
    OR has_table_privilege('anon', 'public.pharmacy_dispensing_plans', 'MAINTAIN')
  ),
  'anonymous role has no direct privileges on pharmacy_dispensing_plans'
);
SELECT ok(
  NOT (
    has_table_privilege('anon', 'public.pharmacy_pos_sales', 'SELECT')
    OR has_table_privilege('anon', 'public.pharmacy_pos_sales', 'INSERT')
    OR has_table_privilege('anon', 'public.pharmacy_pos_sales', 'UPDATE')
    OR has_table_privilege('anon', 'public.pharmacy_pos_sales', 'DELETE')
    OR has_table_privilege('anon', 'public.pharmacy_pos_sales', 'TRUNCATE')
    OR has_table_privilege('anon', 'public.pharmacy_pos_sales', 'MAINTAIN')
  ),
  'anonymous role has no direct privileges on pharmacy_pos_sales'
);
SELECT ok(
  NOT (
    has_table_privilege('anon', 'public.pharmacy_goods_receipts', 'SELECT')
    OR has_table_privilege('anon', 'public.pharmacy_goods_receipts', 'INSERT')
    OR has_table_privilege('anon', 'public.pharmacy_goods_receipts', 'UPDATE')
    OR has_table_privilege('anon', 'public.pharmacy_goods_receipts', 'DELETE')
    OR has_table_privilege('anon', 'public.pharmacy_goods_receipts', 'TRUNCATE')
    OR has_table_privilege('anon', 'public.pharmacy_goods_receipts', 'MAINTAIN')
  ),
  'anonymous role has no direct privileges on pharmacy_goods_receipts'
);

-- Dispensing and POS mutations remain behind their SECURITY DEFINER workflow RPCs.
SELECT ok(
  has_table_privilege('authenticated', 'public.pharmacy_dispensing_plans', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_dispensing_plans', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_dispensing_plans', 'UPDATE')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_dispensing_plans', 'DELETE')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_dispensing_plans', 'TRUNCATE')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_dispensing_plans', 'MAINTAIN'),
  'authenticated dispensing-plan access is read-only at table level'
);
SELECT ok(
  has_table_privilege('authenticated', 'public.pharmacy_pos_sales', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_pos_sales', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_pos_sales', 'UPDATE')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_pos_sales', 'DELETE')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_pos_sales', 'TRUNCATE')
  AND NOT has_table_privilege('authenticated', 'public.pharmacy_pos_sales', 'MAINTAIN'),
  'authenticated POS access is read-only at table level'
);

-- Goods receipt create/approve/reverse operations retain the pharmacist/admin RLS workflow.
SELECT ok(
  has_table_privilege('authenticated', 'public.pharmacy_goods_receipts', 'SELECT')
  AND has_table_privilege('authenticated', 'public.pharmacy_goods_receipts', 'INSERT')
  AND has_table_privilege('authenticated', 'public.pharmacy_goods_receipts', 'UPDATE')
  AND has_table_privilege('authenticated', 'public.pharmacy_goods_receipts', 'DELETE'),
  'authenticated goods-receipt workflow privileges are preserved'
);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.pharmacy_dispensing_plans'::regclass),
  'dispensing-plan RLS remains enabled'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.pharmacy_pos_sales'::regclass),
  'POS RLS remains enabled'
);
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.pharmacy_goods_receipts'::regclass),
  'goods-receipt RLS remains enabled'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='pharmacy_dispensing_plans' AND policyname='pharmacy plan staff access'),
  'dispensing-plan staff policy is preserved'
);
SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='pharmacy_pos_sales' AND policyname='pharmacy pos staff access'),
  'POS staff policy is preserved'
);
SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='pharmacy_goods_receipts' AND policyname='gr_pharma_insert')
  AND EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='pharmacy_goods_receipts' AND policyname='gr_pharma_update')
  AND EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='pharmacy_goods_receipts' AND policyname='gr_pharma_delete'),
  'goods-receipt pharmacist/admin write policies are preserved'
);

SELECT ok(
  has_table_privilege('service_role', 'public.pharmacy_dispensing_plans', 'SELECT')
  AND has_table_privilege('service_role', 'public.pharmacy_dispensing_plans', 'INSERT')
  AND has_table_privilege('service_role', 'public.pharmacy_dispensing_plans', 'UPDATE')
  AND has_table_privilege('service_role', 'public.pharmacy_dispensing_plans', 'DELETE'),
  'service role retains dispensing-plan workflow access'
);
SELECT ok(
  has_table_privilege('service_role', 'public.pharmacy_pos_sales', 'SELECT')
  AND has_table_privilege('service_role', 'public.pharmacy_pos_sales', 'INSERT')
  AND has_table_privilege('service_role', 'public.pharmacy_pos_sales', 'UPDATE')
  AND has_table_privilege('service_role', 'public.pharmacy_pos_sales', 'DELETE'),
  'service role retains POS workflow access'
);
SELECT ok(
  has_table_privilege('service_role', 'public.pharmacy_goods_receipts', 'SELECT')
  AND has_table_privilege('service_role', 'public.pharmacy_goods_receipts', 'INSERT')
  AND has_table_privilege('service_role', 'public.pharmacy_goods_receipts', 'UPDATE')
  AND has_table_privilege('service_role', 'public.pharmacy_goods_receipts', 'DELETE'),
  'service role retains goods-receipt workflow access'
);

SELECT * FROM finish();
ROLLBACK;
