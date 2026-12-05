# Forward SECURITY DEFINER search_path correction — 2026-12-05

## Finding

The first CI pass after the pharmacy and invoice workflow additions exposed ten SECURITY DEFINER declarations in post-baseline candidate migrations that used a pinned `pg_catalog, public` search path instead of the repository's stricter empty-search-path contract. The functions' table, auth and application-function references are schema-qualified. A later, forward-only ALTER FUNCTION correction is safer than rewriting already-staged migration files.

## Correction

`20261205230000_harden_remaining_security_definer_search_paths.sql` applies `ALTER FUNCTION ... SET search_path = ''` to the exact ten observed signatures:

- `create_ai_report_request(uuid,text)`
- `schedule_video_session(uuid,timestamptz,text)`
- `transition_fertility_cycle_workflow(uuid,text,text)`
- `has_facility_access(uuid,uuid)`
- `current_user_has_facility_access(uuid)`
- `get_missing_billing_tariffs(uuid)`
- `patient_coverage_details(uuid)`
- `pay_selected_invoice_items(uuid,uuid[],text,text)`
- `update_insurance_claim_financials(uuid,numeric,numeric,text,text)`
- `transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text)`

The correction changes only function configuration. It does not replace function bodies, change signatures, alter grants, or change application behavior. A ten-assertion pgTAP contract verifies SECURITY DEFINER status and the empty search_path for each exact signature. The source contract recognizes only these exact forward overrides while continuing to reject uncorrected SECURITY DEFINER declarations. Both the source contract and pgTAP file are registered as required Migration-contract assets and included in migration-parity validation.

## Deployment boundary

This migration and its database contract are staged only. No hosted function configuration or schema was changed. Clean replay remains blocked by the known duplicate migration-version groups; do not apply this candidate to the hosted database until the full historical chain is reconciled and isolated replay succeeds.
