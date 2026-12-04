BEGIN;
SELECT plan(14);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
      AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'
      AND p.prosecdef
  ),
  'discharge claim wrapper retains its SECURITY DEFINER signature'
);

SELECT ok(
  (SELECT p.proconfig @> ARRAY['search_path=""']
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'discharge claim wrapper keeps its empty pinned search_path'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%assert_patient_facility_context(v_patient_id)%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'discharge claim wrapper asserts patient and TEST-0001 facility context directly'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%v_admission_facility IS DISTINCT FROM v_patient_facility%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'discharge admission must match the patient facility'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%WHERE i.id=v_invoice_id FOR UPDATE%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'invoice row is locked before checking active claim uniqueness'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%v_invoice_patient_id IS DISTINCT FROM v_patient_id%'
     AND pg_get_functiondef(p.oid) ILIKE '%v_invoice_facility IS DISTINCT FROM v_patient_facility%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'invoice patient and facility lineage are both checked'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%c.status NOT IN (''voided'',''rejected'')%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'existing-claim lookup matches the hosted active-claim index predicate'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%WHERE c.invoice_id=v_invoice_id%'
     AND pg_get_functiondef(p.oid) NOT ILIKE '%WHERE c.invoice_id=v_invoice_id AND c.payer_name%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'active claim lookup is invoice-wide rather than incorrectly payer-filtered'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%v_existing_payer IS DISTINCT FROM v_payer%'
     AND pg_get_functiondef(p.oid) ILIKE '%different payer%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'different payer cannot silently reuse or violate the one-active-claim invariant'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%pg_catalog.pg_advisory_xact_lock%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'discharge handoff remains serialized against replay'
);

SELECT ok(
  has_function_privilege('authenticated','public.create_discharge_insurance_claim(uuid,text,text)','EXECUTE')
  AND has_function_privilege('service_role','public.create_discharge_insurance_claim(uuid,text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.create_discharge_insurance_claim(uuid,text,text)','EXECUTE'),
  'discharge claim wrapper remains authenticated/service-role only'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%create_insurance_claim_draft%'
     AND pg_get_functiondef(p.oid) ILIKE '%discharge_insurance_claim_created%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'claim draft creation and audit behavior are preserved'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%reconcile_discharge_billing(_notification_id)%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'existing discharge reconciliation workflow remains the source of billable totals'
);


SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%v_existing_patient_id IS DISTINCT FROM v_patient_id%'
     AND pg_get_functiondef(p.oid) ILIKE '%v_existing_facility_id IS DISTINCT FROM v_patient_facility%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='create_discharge_insurance_claim'
     AND pg_get_function_identity_arguments(p.oid)='_notification_id uuid, _payer_name text, _member_number text'),
  'existing active claim patient and facility lineage must match the invoice'
);

SELECT * FROM finish();
ROLLBACK;
