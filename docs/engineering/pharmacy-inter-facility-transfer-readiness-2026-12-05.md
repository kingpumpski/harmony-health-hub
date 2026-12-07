# Pharmacy inter-facility transfer readiness — 2026-12-05

## Read-only hosted findings

- `pharmacy_inventory` has 10 rows; 5 have NULL `facility_id` and 5 are facility-attributed.
- Inventory carries `catalogue_id`, `batch_number`, `expiry_date`, `pack_size`, brand/generic/strength/form and quantity. `catalogue_id` and `facility_id` are nullable.
- The hosted `facility_memberships` relation has facility membership and an `access_scope` field, but no pharmacy-specific dispatch/receive permission. The active membership sample has 16 memberships across 15 users and 3 facilities; all observed active membership scopes are `facility`.
- The active-facility selection sample has 16 selections across 16 users and 2 facilities.
- The live `has_facility_access(uuid,uuid)` function grants access to any non-null facility to a user with `system_superuser`, and its test-user allowance is an OR branch. The live `current_user_facility_id()` checks superuser status before test-user status. The staged `20261203150000_enforce_test_user_facility_helper_boundaries.sql` corrects this class of test-user boundary drift but is not deployed.

No row-level inventory details, user identifiers, membership identifiers or facility identifiers were copied into this report. No data was changed.

## Why transfer posting remains blocked

A transfer cannot safely be implemented as one RPC that mutates both facilities. A generic `has_facility_access` check is insufficient to prove independent authority to dispatch from one facility and receive into another, particularly while the live superuser/test-user helper behavior remains different from the staged correction.

A destination batch cannot be selected by drug name alone. The current inventory model permits missing catalogue identity and missing batch identity; merging by text can combine distinct batches, expiry dates, pack sizes or unit semantics. Five of ten current inventory rows also lack facility attribution and must not be assigned by guesswork.

## Required transfer contract before implementation

1. Sender creates a request with explicit source facility, source inventory batch, intended destination facility, requested quantity, catalogue identity, batch number, expiry, pack size/unit semantics and reason.
2. Dispatch requires source-facility authority and an independent reviewer where policy requires it. The transaction locks the source batch, reduces source stock and appends a transfer-out movement atomically.
3. Dispatched transfers become immutable in-transit records; a second dispatch is idempotent or rejected, never duplicated.
4. Receiver must be authorized at the destination facility and independently confirm actual received quantity.
5. Destination batch resolution must be explicit: match an exact compatible batch or create a new batch with validated catalogue, batch, expiry and pack metadata. No fuzzy auto-merge.
6. Receiving posts destination stock and transfer-in movement atomically, paired to the source transfer reference.
7. Short receipt, damage, rejection, loss in transit and cancellation use explicit exception and compensating movement records; they must not silently rewrite the dispatch quantity.
8. Both facilities receive an auditable paired transfer view. Cross-facility reads expose only the transfer records required by each side.

## Next safe actions

- Reconcile the facility helper migration through historical provenance and disposable clean replay before relying on its corrected behavior.
- Define facility-specific pharmacy dispatch/receive authorization rather than inferring it from a global role or generic facility membership.
- Resolve NULL-facility inventory only from authoritative ownership evidence; otherwise retain it as an exception queue.
- Design and test destination batch resolution and unit/pack conversions before writing transfer migrations or UI.

This is a readiness assessment only. No transfer table, RPC, policy, stock mutation, migration apply or hosted data repair was performed.

## Follow-up hosted catalog verification — 2026-12-07

A second read-only catalog pass confirmed the transfer blockers and added the following exact aggregate observations:

- `public.pharmacy_stock_movements` does not exist in the hosted schema. The repository candidate that introduces the stock movement ledger is not deployed, so no hosted transfer movement history or paired transfer lineage exists.
- Hosted `pharmacy_inventory` still has 10 rows: 5 have NULL `facility_id`; all 10 have no usable `batch_number`; all 10 have NULL `pack_size`; 4 have NULL `expiry_date`. Catalogue identity is populated on all 10 rows.
- Hosted `facility_memberships` has 16 rows; all 16 active rows use the generic `facility` access scope. No pharmacy-specific dispatch/receive scope is represented by this relation.
- The live `current_user_has_facility_access(uuid)` helper allows an OR path through `has_facility_access` and `private.current_user_has_facility_data_scope(...,'patient_read')` after its test-facility branch. This is a general facility-read helper, not proof of pharmacy transfer authority.
- The live `has_facility_access(uuid,uuid)` still grants the superuser and membership paths as OR alternatives to its test-user branch. The live `current_user_facility_id()` still evaluates the superuser branch before the test-user branch.

The attempted read of `pharmacy_stock_movements` returned PostgreSQL `42P01` (relation does not exist); no fallback or schema creation was attempted. No rows, schema, grants, functions or migration ledger were changed.

## Revised implementation gate

Transfer development remains blocked on three independently testable prerequisites:

1. Resolve and verify the facility-helper migration through the repository's historical provenance gate and a clean disposable replay; do not assume the staged fix is active.
2. Establish an explicit pharmacy dispatch/receive authorization model with independent source and destination checks. Generic facility membership and patient-read scope are insufficient.
3. Reconcile existing inventory into batch-aware records using authoritative source evidence. Current missing batch/pack metadata and five unassigned facility records prevent safe automatic source/destination batch matching.

Only after those gates pass should the transfer lifecycle be implemented. It must use the stock movement ledger and preserve append-only transfer-out/transfer-in pairing, in-transit state, independent receiving quantity, and explicit discrepancy handling.
