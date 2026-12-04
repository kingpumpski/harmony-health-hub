BEGIN;
SELECT plan(12);

SELECT ok(
  (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path="pg_catalog, public"']
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='update_insurance_claim_financials'
     AND pg_get_function_identity_arguments(p.oid)='_claim_id uuid, _amount_approved numeric, _amount_paid numeric, _claim_number text, _rejection_reason text'),
  'financial update retains its SECURITY DEFINER signature and pinned search_path'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%_amount_paid IS DISTINCT FROM c.amount_paid%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='update_insurance_claim_financials'),
  'financial update rejects caller-supplied paid amount changes'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%SET amount_approved=%'
      AND pg_get_functiondef(p.oid) NOT ILIKE '%amount_paid=COALESCE(_amount_paid%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='update_insurance_claim_financials'),
  'financial update no longer writes amount_paid'
);

SELECT ok(
  (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path="pg_catalog, public"']
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='transition_insurance_claim_canonical'
     AND pg_get_function_identity_arguments(p.oid)='_claim_id uuid, _status text, _amount_approved numeric, _amount_paid numeric, _rejection_reason text, _notes text'),
  'status transition retains its SECURITY DEFINER signature and pinned search_path'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%Claim cannot be marked paid without a verified insurer settlement%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='transition_insurance_claim_canonical'),
  'status transition blocks paid status until verified settlement exists'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%_amount_paid IS DISTINCT FROM c.amount_paid%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='transition_insurance_claim_canonical'),
  'status transition rejects caller-supplied paid amount changes'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) NOT ILIKE '%paid_at=CASE WHEN _status=''paid''%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='transition_insurance_claim_canonical'),
  'status transition no longer writes paid_at from an unsupported status change'
);

SELECT ok(
  has_function_privilege('authenticated','public.update_insurance_claim_financials(uuid,numeric,numeric,text,text)','EXECUTE')
  AND has_function_privilege('service_role','public.update_insurance_claim_financials(uuid,numeric,numeric,text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.update_insurance_claim_financials(uuid,numeric,numeric,text,text)','EXECUTE'),
  'financial update ACL remains authenticated and service-role only'
);

SELECT ok(
  has_function_privilege('authenticated','public.transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text)','EXECUTE')
  AND has_function_privilege('service_role','public.transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text)','EXECUTE'),
  'status transition ACL remains authenticated and service-role only'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%assert_patient_facility_context(c.patient_id)%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='update_insurance_claim_financials'),
  'financial update preserves patient facility assertion'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%assert_patient_facility_context(c.patient_id)%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='transition_insurance_claim_canonical'),
  'status transition preserves patient facility assertion'
);

SELECT ok(
  (SELECT pg_get_functiondef(p.oid) ILIKE '%INSERT INTO public.insurance_claim_events%'
   FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='transition_insurance_claim_canonical'),
  'status transitions retain append-only event recording'
);

SELECT * FROM finish();
ROLLBACK;
