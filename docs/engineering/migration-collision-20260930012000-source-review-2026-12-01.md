# Migration collision source review: 20260930012000

Reviewed: 2026-12-01

## Scope and disposition

Two distinct historical migrations share version `20260930012000`:

- `20260930012000_harden_department_queue_multirole.sql`
- `20260930012000_harden_high_risk_rpc_execution_boundaries.sql`

They alter different RPCs and serve different security purposes. No same-function replacement conflict was found between the two files. Preserve both historical sources; do not rename, delete, merge, or automatically renumber them. The shared historical version remains blocked for hosted identity/replay until the original execution provenance and canonical baseline are reconciled.

## A. Department queue authorization and later facility repair

The multi-role source replaces `get_department_queue(text,integer)` as a `SECURITY DEFINER` table-returning function. It:
- requires an authenticated caller and a valid bounded limit;
- authorizes the caller against the requested department using assigned roles and the canonical profile department, with admin/IT-admin exceptions;
- normalizes department aliases;
- returns active queue rows joined to service orders and patients, including patient name/code and service amount;
- revokes execution from PUBLIC/anon and grants it to authenticated.

The original query did not constrain the queue, service order, or patient to the caller's active facility. This was a material cross-facility exposure risk for a privileged RPC returning patient-identifying information. The source itself is not sufficient as the final facility-isolation contract.

Two later forward migrations repair the boundary:
- `20261127090000_fix_department_queue_facility_scope.sql`
- `20261127100400_fix_department_queue_facility_scope.sql`

Their SQL bodies are identical after stripping comments and normalizing whitespace/case. Both require active facility context except for explicit platform roles (`it_admin` and `system_superuser`), and require `department_queues.facility_id`, `service_orders.facility_id`, and `patients.facility_id` all to equal the active facility for non-platform callers. Facility `admin` retains departmental troubleshooting authorization but is not included in the platform-wide bypass. Operational users must satisfy both role and profile-department checks. The later source contract `scripts/department-queue-facility-repair-contract.mjs` pins the facility predicates and ACL.

The application page `src/pages/DepartmentQueue.tsx` calls the RPC with the user's profile department and does not supply a facility identifier; facility context is therefore correctly enforced server-side rather than trusted from the browser.

**Remaining runtime requirements:** verify on disposable PostgreSQL that missing active facility is rejected for facility-bound callers, platform roles can access the intended cross-facility queue, facility admins cannot cross facilities, and mismatched queue/order/patient facility lineage is excluded. Confirm RLS/realtime behavior independently; the RPC filter does not prove realtime event payload isolation.

## B. High-risk RPC execution boundaries

The second migration applies `search_path = pg_catalog, public` and explicit authenticated-only EXECUTE grants to these eight RPCs:
- `create_ai_clinical_session(uuid,text,jsonb,jsonb)`
- `create_lab_order_with_payment_gate(uuid,text,text,text,text,numeric)`
- `create_imaging_order_with_payment_gate(uuid,uuid,text,text,text,text,text,numeric)`
- `create_insurance_claim_draft(uuid,text,text,numeric,uuid)`
- `create_pharmacy_pos_sale(uuid,uuid,integer)`
- `update_patient_workflow(uuid,jsonb)`
- `upload_patient_document_metadata(uuid,text,text,text,text,bigint,text)`
- `search_patient_directory(text,integer)`

This migration explicitly states that it does not itself enable patient/facility tenancy. Search-path hardening and authenticated EXECUTE grants are not substitutes for role authorization, patient ownership, facility lineage, or workflow-state checks.

Later source evolution changes selected functions' search paths and authorization boundaries. For example, `20261004200500_harden_remaining_clinical_workflows_v2.sql` adds patient-facility assertions to selected clinical workflows and resets their search paths to empty; `20261004241000_harden_operational_workspace_read_boundaries.sql` sets the department queue reader's search path to empty and reasserts its ACL. These are ordered follow-ups, not evidence that every function in the original eight-function set has passed isolated authorization testing.

The repository's `scripts/authorization-high-risk-manifest.json` continues to mark patient-scoped high-risk functions as requiring isolated regression. Keep that status until two-facility tests cover both read and mutation paths, including ownership mismatch, missing facility context, workflow transitions, and concurrent updates.

## Replay and execution boundary

- Preserve both colliding source files and all later forward repairs.
- Do not replay either historical file independently against hosted Supabase based only on this review.
- Do not infer that the duplicate later queue repairs were both executed merely because both are present in the repository.
- Run clean-bootstrap and existing-install upgrade tests separately in disposable PostgreSQL/Supabase environments.
- No SQL was applied; no hosted database, migration ledger, patient row, or live authorization state was changed.
- No Node, pgTAP, clean-install, or upgrade test execution is claimed by this source review.
