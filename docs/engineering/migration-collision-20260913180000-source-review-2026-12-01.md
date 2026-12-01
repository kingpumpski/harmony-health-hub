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

**Outstanding review item:** the reviewed follow-up chain does not yet establish that `update_appointment_workflow` itself was replaced with an equivalent active-facility and empty-search-path implementation. Its original predicate permits an admin or front-desk user to update an appointment by ID without an explicit facility comparison, and its SECURITY DEFINER search path is `public`. The direct-table lockdown makes this RPC boundary especially important. Before changing it, inspect every frontend/RPC caller, current function definition, role expectations and test-mode behavior; then add a narrowly scoped forward-only repair and regression contract if the gap is confirmed. Do not assume the hardened claim path makes every update safe.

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

The original RPC uses SECURITY DEFINER with `search_path=public`. A later trigger-function search-path migration is not evidence that this submission RPC itself was hardened. Verify its final `proconfig`, effective ACLs, facility predicate and the underlying `has_facility_access` implementation. Also verify that the final table grants/RLS and submission write-boundary policies remain consistent with this RPC.

## Disposition

`ordered_partial_order_review`: preserve both sources as distinct historical migrations. The same timestamp remains unresolved for hosted identity/provenance. The principal follow-up is a targeted audit of `update_appointment_workflow` and final Reports Center function catalog state. Run separate clean-bootstrap and existing-install upgrade tests before replay authorization. No hosted Supabase change or database test is claimed.
