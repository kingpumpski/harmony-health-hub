BEGIN;
SELECT plan(10);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.proname='pay_selected_invoice_items'
      AND pg_get_function_identity_arguments(p.oid)='_invoice_id uuid, _item_ids uuid[], _method text, _reference text'
      AND p.prosecdef
  ),
  'selected invoice payment retains its SECURITY DEFINER signature'
);

SELECT ok(
  (SELECT p.proconfig @> ARRAY['search_path="pg_catalog, public"']
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='pay_selected_invoice_items'
     AND pg_get_function_identity_arguments(p.oid)='_invoice_id uuid, _item_ids uuid[], _method text, _reference text'),
  'selected invoice payment keeps its pinned search_path'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%assert_patient_facility_context(v_patient_id)%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='pay_selected_invoice_items'
     AND pg_get_function_identity_arguments(p.oid)='_invoice_id uuid, _item_ids uuid[], _method text, _reference text'),
  'payment collection asserts patient facility context'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%ii.facility_id IS DISTINCT FROM v_invoice_facility%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='pay_selected_invoice_items'
     AND pg_get_function_identity_arguments(p.oid)='_invoice_id uuid, _item_ids uuid[], _method text, _reference text'),
  'payment collection validates every selected item facility'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%lower(btrim(p.reference))=lower(v_reference)%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='pay_selected_invoice_items'
     AND pg_get_function_identity_arguments(p.oid)='_invoice_id uuid, _item_ids uuid[], _method text, _reference text'),
  'payment reference lookup is case and whitespace normalized'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%v_existing_item_ids IS DISTINCT FROM v_requested_item_ids%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='pay_selected_invoice_items'
     AND pg_get_function_identity_arguments(p.oid)='_invoice_id uuid, _item_ids uuid[], _method text, _reference text'),
  'idempotent replay requires the exact same invoice item set'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%v_existing_payment.method IS DISTINCT FROM v_method%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   JOIN pg_proc f ON f.oid=p.oid
   WHERE n.nspname='public' AND p.proname='pay_selected_invoice_items'
     AND pg_get_function_identity_arguments(p.oid)='_invoice_id uuid, _item_ids uuid[], _method text, _reference text'),
  'idempotent replay rejects a changed payment method'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%v_invoice_status NOT IN (''pending'',''partially_paid'')%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='pay_selected_invoice_items'
     AND pg_get_function_identity_arguments(p.oid)='_invoice_id uuid, _item_ids uuid[], _method text, _reference text'),
  'new payment is restricted to open invoices after replay handling'
);

SELECT ok(
  to_regclass('public.payments_invoice_reference_uidx') IS NOT NULL,
  'unique invoice/reference index backs the replay boundary'
);

SELECT ok(
  has_function_privilege('authenticated','public.pay_selected_invoice_items(uuid,uuid[],text,text)','EXECUTE')
  AND has_function_privilege('service_role','public.pay_selected_invoice_items(uuid,uuid[],text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.pay_selected_invoice_items(uuid,uuid[],text,text)','EXECUTE'),
  'payment RPC remains authenticated and service-role only'
);

SELECT * FROM finish();
ROLLBACK;
