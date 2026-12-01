# Migration collision source review: 20261002130000

Reviewed: 2026-12-01

## Scope and disposition

Two distinct migrations share version `20261002130000`:

- `20261002130000_pharmacy_global_catalogue_facility_stock_and_safety.sql`
- `20261002130000_scope_appointment_workflows_to_active_facility.sql`

The pharmacy source establishes a shared medication catalogue with facility-owned stock and pharmacy workflows. The appointment source scopes worklist, schedulable-patient lookup, and appointment creation to the caller's active facility. They target different object families; no same-function or same-table replacement conflict between these two files was identified in this source review.

Preserve both files. Do not infer hosted execution identity from repository order, rename either file, or replay them independently against hosted Supabase before migration provenance and the canonical baseline are reconciled.

## A. Pharmacy catalogue and facility stock

The pharmacy migration:
- creates a shared `medication_catalogue` with normalized uniqueness;
- adds facility attribution, catalogue linkage, barcode and NHIS price/claim fields to `pharmacy_inventory`;
- backfills catalogue entries from existing stock without guessing legacy facility ownership;
- keeps inventory without verified facility attribution unassigned;
- restricts direct inventory DML and exposes validated SECURITY DEFINER RPCs;
- creates/updates pharmacy workspace, inventory, sale and dispensing workflows with explicit authenticated EXECUTE grants.

The source includes important facility-boundary controls, but its initial `get_pharmacy_workspace(integer)` has an admin-specific bypass in patient, prescription and dispensing-plan reads. A facility admin can therefore receive patient/dispensing context beyond the active facility in this initial definition. The source is not the final effective authorization contract.

Later forward repair `20261127100300_fix_pharmacy_workspace_admin_facility_scope.sql` corrects this by requiring active-facility predicates for patient and dispensing-plan reads even for facility admins. The existing source contract `scripts/pharmacy-workspace-facility-repair-contract.mjs` explicitly guards against reintroducing the admin bypass. Preserve that later repair; do not treat the original migration in isolation as safe for multi-facility deployment.

Other pharmacy safety requirements remain:
- legacy stock with NULL facility attribution must remain unavailable for dispensing until an authorized, audited assignment process records verified ownership;
- global catalogue visibility must not imply global stock visibility;
- stock mutations, POS sales, dispensing, returns/reversals and NHIS allocations require isolated workflow and concurrency tests;
- confirm the final effective RLS policies and function ACLs after all later migrations.

## B. Appointment facility scope

The appointment migration replaces:
- `get_appointment_worklist(integer)`;
- `get_appointment_schedulable_patients(integer)`;
- both supported `create_appointment_workflow` overloads.

The readers require authenticated, authorized clinical/front-desk roles and an active facility. Worklist rows require both appointment and patient facility IDs to match the active facility. Schedulable patients require facility attribution and active-facility equality. Appointment creation checks the caller's active facility and verifies that the selected patient belongs to it before inserting the appointment with the patient's facility ID. The source explicitly avoids treating administrative role membership as a cross-facility appointment context.

The existing `scripts/appointment-scheduling-facility-contract.mjs` checks the earlier schedulable-patient contract and UI behavior; the current migration source itself should remain included in disposable database regression. Later facility-context repairs and reassertions must be replayed in order, not substituted for the original migration.

## Replay and verification boundary

1. Preserve both colliding files and all later pharmacy/appointment forward repairs.
2. Verify the canonical table columns, facility foreign keys, RLS policies, and function signatures on a disposable clean bootstrap.
3. Run a separate upgrade replay with representative legacy pharmacy inventory that has known, unknown and conflicting facility attribution.
4. Test two facilities: catalogue visibility may be shared, but stock, prescriptions, dispensing plans, POS sales, appointments and patient lookup must remain facility-scoped.
5. Test platform superuser behavior separately from facility-admin behavior.
6. Execute pharmacy stock/dispensing and appointment creation under concurrent sessions to validate row locks, uniqueness and state transitions.
7. Reconcile hosted migration identity before any production replay or ledger update.

This was a read-only source review. No SQL was applied, no hosted Supabase database or ledger was changed, and no Node/pgTAP or disposable PostgreSQL test execution is claimed.
