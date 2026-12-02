# Migration collision source review: 20260913180000

Reviewed on 2026-12-01 against the governance branch and the later appointment/Reports Center follow-up migrations. This is a source-level review only; hosted execution provenance and final database catalog state remain unknown.

## Colliding sources

- `20260913180000_reconcile_appointments_operational_workflow.sql`
- `20260913180000_reports_center_submission_rbac.sql`

The sources modify separate domains. No same-object DDL conflict was found. Preserve both historical files; do not rename, delete, merge, or assign a synthetic execution order based only on filenames.

## Appointment workflow source and later evolution

The appointment migration adds attending/claim/treatment lifecycle columns and indexes, then defines:
- `create_appointment_workflow(uuid,timestamptz,text,text)`
- `claim_appointment(uuid)`
- `update_appointment_workflow(uuid,timestamptz,text,text,text,text)`

The original functions are SECURITY DEFINER with `search_path=public`. Their original role checks do not enforce active-facility/patient-facility consistency. The source also grants authenticated EXECUTE without explicitly revoking PUBLIC/anon on these three functions at this point.

Later source evolution materially changes the contract:
- `20260914143000_appointment_direct_write_lockdown.sql` revokes direct appointment table DML and reasserts authenticated-only execution for the lifecycle RPCs.
- `20260926002111_appointment_clinician_rpc_reconciliation.sql` adds a second creation overload and later replaces the worklist/creation RPCs, but those interim definitions still use `search_path=public` and lack the later facility constraints.
- `20261002130000_scope_appointment_workflows_to_active_facility.sql` replaces the worklist and both creation overloads with active-facility/patient-facility checks and empty search paths.
- `20261002191500_harden_appointment_claim_test_mode_boundary.sql` replaces the claim RPC with active-facility and TEST-0001 boundary checks and an empty search path.
- Later start-encounter repairs further enforce patient/appointment/encounter facility lineage.

**Confirmed follow-up and forward repair:** `20261001152932_harden_authenticated_clinical_mutation_boundaries.sql` replaces only the six-argument `update_appointment_workflow(uuid,timestamptz,text,text,text,text)` overload with an empty search path and active-facility checks. The separate eight-argument overload created by `20260926100000_appointment_ui_workflow_refinement.sql` remains SECURITY DEFINER with `search_path=public`, lacks patient/appointment facility checks and has authenticated EXECUTE. Repository search found no current frontend RPC caller for this eight-argument overload, but the authenticated RPC remains externally callable. Forward-only migration `20261201160000_harden_appointment_update_facility_overload.sql` now preserves its eight-argument signature and optional fields while adding empty search_path, patient/appointment facility consistency, active-facility checks for non-privileged users, TEST-0001 isolation before administrator exceptions, assignment authorization and authenticated-only EXECUTE. Source contract `scripts/appointment-update-facility-overload-contract.mjs` is wired into `test` and `test:migration-parity`. This is source-level evidence only; Node/pgTAP and clean/upgrade PostgreSQL replay remain unexecuted.

## Reports Center submission RBAC source and later evolution

`mark_report_submissions_submitted(uuid[])`:
- Requires an authenticated user and one of admin, practitioner, nurse, midwife or specialist nurse.
- Updates only pending/overdue submissions.
- Filters rows through `has_facility_access(v_user, rs.facility_id)`.
- Records submitted actor and timestamps.
- Revokes PUBLIC EXECUTE and grants authenticated EXECUTE.

Later migrations further harden Reports Center execution and table access:
- function execute hardening and anon restriction migrations target this RPC;
- table privilege hardening removes anon/authenticated broad table access then restores authenticated SELECT;
- the Reports Center write-boundary and transition migrations establish controlled mutation paths and state integrity.

The original RPC uses SECURITY DEFINER with `search_path=public`, but the later source chain does pin the effective function/helper paths and restrict execution: `20260929221500_harden_security_definer_notification_facility_paths_batch10.sql` sets the submission RPC to `search_path=pg_catalog, public`; `20260929224500_harden_security_definer_internal_trigger_paths_batch12.sql` applies the same pin to `has_facility_access(uuid,uuid)`; `20260914011615` revokes PUBLIC and grants authenticated EXECUTE for the submission RPC/helper; and `20260914011627` revokes anon EXECUTE. The RPC checks its clinical role set and filters updated rows through `has_facility_access(auth.uid(),facility_id)` and pending/overdue status. The Reports Center mutation contract asserts facility-scoped RLS, submitter/admin update conditions and the protected RPC grants. This resolves the source-level search_path/ACL concern; final catalog grants, RLS behavior and helper semantics still require disposable PostgreSQL/catalog verification.

## Disposition

`ordered_partial_order_review`: preserve both sources as distinct historical migrations. The same timestamp remains unresolved for hosted identity/provenance. The principal follow-up is a targeted audit of `update_appointment_workflow` and final Reports Center function catalog state. Run separate clean-bootstrap and existing-install upgrade tests before replay authorization. No hosted Supabase change or database test is claimed.


## Additional forward-only hardening (2026-12-02)

A further review tightened the Reports Center submission RPC from its later `search_path=pg_catalog, public` pin to an empty search path. The new migration `20261202120000_harden_reports_center_submission_rpc.sql` preserves the existing signature, authenticated role allow-list, pending/overdue transition, facility predicate and submitted-by/timestamp behavior. It explicitly revokes EXECUTE from PUBLIC, anon and authenticated before granting it back only to authenticated. This is defense-in-depth; the earlier source review had already identified later path and ACL hardening. The new source contract and six-assertion pgTAP catalog contract are registered in migration parity/asset validation. No PostgreSQL replay or hosted apply has occurred.
