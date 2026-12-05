-- Pin the remaining post-baseline SECURITY DEFINER candidates to an empty
-- search_path without rewriting their already-staged function bodies or ACLs.
BEGIN;

ALTER FUNCTION public.create_ai_report_request(uuid,text) SET search_path = '';
ALTER FUNCTION public.schedule_video_session(uuid,timestamp with time zone,text) SET search_path = '';
ALTER FUNCTION public.transition_fertility_cycle_workflow(uuid,text,text) SET search_path = '';
ALTER FUNCTION public.has_facility_access(uuid,uuid) SET search_path = '';
ALTER FUNCTION public.current_user_has_facility_access(uuid) SET search_path = '';
ALTER FUNCTION public.get_missing_billing_tariffs(uuid) SET search_path = '';
ALTER FUNCTION public.patient_coverage_details(uuid) SET search_path = '';
ALTER FUNCTION public.pay_selected_invoice_items(uuid,uuid[],text,text) SET search_path = '';
ALTER FUNCTION public.update_insurance_claim_financials(uuid,numeric,numeric,text,text) SET search_path = '';
ALTER FUNCTION public.transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text) SET search_path = '';

NOTIFY pgrst, 'reload schema';
COMMIT;
