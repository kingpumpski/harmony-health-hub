BEGIN;
SELECT plan(7);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = ANY (ARRAY[
        'invoices', 'invoice_items', 'payments', 'insurance_claims',
        'billing_item_payments', 'billing_tariff_adjustments'
      ])
      AND NOT c.relrowsecurity
  )
  AND (
    SELECT count(*)
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = ANY (ARRAY[
        'invoices', 'invoice_items', 'payments', 'insurance_claims',
        'billing_item_payments', 'billing_tariff_adjustments'
      ])
  ) = 6,
  'RLS remains enabled on all six financial tables'
);

SELECT ok(
  (
    SELECT bool_and(has_table_privilege('authenticated', format('public.%I', table_name), 'SELECT'))
    FROM unnest(ARRAY[
      'invoices', 'invoice_items', 'payments', 'insurance_claims',
      'billing_item_payments', 'billing_tariff_adjustments'
    ]) AS table_name
  ),
  'authenticated users retain SELECT on all six financial tables'
);

SELECT ok(
  (
    SELECT bool_and(NOT (
      has_table_privilege('authenticated', format('public.%I', table_name), 'INSERT')
      OR has_table_privilege('authenticated', format('public.%I', table_name), 'UPDATE')
      OR has_table_privilege('authenticated', format('public.%I', table_name), 'DELETE')
      OR has_table_privilege('authenticated', format('public.%I', table_name), 'TRUNCATE')
      OR has_table_privilege('authenticated', format('public.%I', table_name), 'REFERENCES')
      OR has_table_privilege('authenticated', format('public.%I', table_name), 'TRIGGER')
      OR has_table_privilege('authenticated', format('public.%I', table_name), 'MAINTAIN')
    ))
    FROM unnest(ARRAY[
      'invoices', 'invoice_items', 'payments', 'insurance_claims',
      'billing_item_payments', 'billing_tariff_adjustments'
    ]) AS table_name
  ),
  'authenticated has SELECT-only table privileges on all six financial tables'
);

SELECT ok(
  (
    SELECT bool_and(NOT (
      has_table_privilege('anon', format('public.%I', table_name), 'SELECT')
      OR has_table_privilege('anon', format('public.%I', table_name), 'INSERT')
      OR has_table_privilege('anon', format('public.%I', table_name), 'UPDATE')
      OR has_table_privilege('anon', format('public.%I', table_name), 'DELETE')
      OR has_table_privilege('anon', format('public.%I', table_name), 'TRUNCATE')
      OR has_table_privilege('anon', format('public.%I', table_name), 'REFERENCES')
      OR has_table_privilege('anon', format('public.%I', table_name), 'TRIGGER')
      OR has_table_privilege('anon', format('public.%I', table_name), 'MAINTAIN')
    ))
    FROM unnest(ARRAY[
      'invoices', 'invoice_items', 'payments', 'insurance_claims',
      'billing_item_payments', 'billing_tariff_adjustments'
    ]) AS table_name
  ),
  'anon has no table privileges on the six financial tables'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_policy p
    JOIN pg_class c ON c.oid = p.polrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = ANY (ARRAY[
        'invoices', 'invoice_items', 'payments', 'insurance_claims',
        'billing_item_payments', 'billing_tariff_adjustments'
      ])
      AND p.polcmd <> 'r'
  )
  AND EXISTS (
    SELECT 1
    FROM pg_policy p
    JOIN pg_class c ON c.oid = p.polrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = ANY (ARRAY[
        'invoices', 'invoice_items', 'payments', 'insurance_claims',
        'billing_item_payments', 'billing_tariff_adjustments'
      ])
      AND p.polcmd = 'r'
      AND p.polroles = ARRAY['authenticated'::regrole::oid]
  ),
  'existing authenticated SELECT-only RLS policy model is preserved'
);

SELECT ok(
  (
    SELECT bool_and(
      has_table_privilege('service_role', format('public.%I', table_name), 'SELECT')
      AND has_table_privilege('service_role', format('public.%I', table_name), 'INSERT')
    )
    FROM unnest(ARRAY[
      'invoices', 'invoice_items', 'payments', 'insurance_claims',
      'billing_item_payments', 'billing_tariff_adjustments'
    ]) AS table_name
  ),
  'service_role retains read and write privileges'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    CROSS JOIN LATERAL aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) acl
    WHERE n.nspname = 'public'
      AND c.relname = ANY (ARRAY[
        'invoices', 'invoice_items', 'payments', 'insurance_claims',
        'billing_item_payments', 'billing_tariff_adjustments'
      ])
      AND acl.grantee = 0
  ),
  'PUBLIC has no direct ACL entries on the six financial tables'
);

SELECT * FROM finish();
ROLLBACK;
