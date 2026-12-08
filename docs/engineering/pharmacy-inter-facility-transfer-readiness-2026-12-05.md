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

## Follow-up authorization-function verification — 2026-12-08

A fresh read-only inspection of the live function definitions confirms the authorization limitation more precisely:

- `public.has_facility_access(uuid,uuid)` is a SECURITY DEFINER helper that accepts an arbitrary user ID and facility ID. It returns true through separate OR branches for an enabled test identity at the configured test facility, a `system_superuser` role, an active selected-facility/membership pair, or the single-active-membership fallback. Its current test-user branch is not an overriding restriction on the other branches.
- `public.current_user_facility_id()` checks `system_superuser` before `hms_current_user_is_test_user()`. A test identity that also acquires a superuser role could therefore take the superuser branch rather than the test-facility branch.
- `public.current_user_has_facility_access(uuid)` is also not a transfer authorization primitive: after its test-facility expression it can return true through generic `has_facility_access` or the private `patient_read` data-scope helper. Patient-read scope does not establish pharmacy dispatch or receiving authority.
- `public.set_active_facility_context(uuid)` writes one active facility selection per user (`ON CONFLICT(user_id)`). It checks test-facility restriction before the final authorization expression, but its current expression still accepts global admin/superuser roles and the generic facility helper. A single selected facility cannot by itself represent simultaneous independent source and destination authorization.

These live definitions are evidence from the hosted database at the time of inspection, not a recommendation to call these functions from a future transfer RPC. They must be revalidated after the facility-helper migration is reconciled and replayed in a disposable database.

### Required authorization design decision

Before transfer implementation, define and test dedicated source and destination checks that bind the authenticated caller to the exact facility, the relevant pharmacy capability (dispatch or receive), and the transfer's current state. A role that can dispatch at the source must not thereby gain receiving authority at the destination. Test identities must be constrained to the configured test facility before any superuser or administrative bypass. Do not expose arbitrary-user authorization probes through client-executable RPCs.

No helper, grant, role, policy, migration or hosted data was changed during this review.

## Follow-up permission-model inventory — 2026-12-08

A read-only schema and permission-catalog review found:

- `facility_memberships` contains only `facility_id`, `user_id`, generic `access_scope`, and active-state/timestamp fields. It has no pharmacy dispatch/receive capability columns or facility-scoped pharmacy role relation.
- The hosted `permissions` catalogue contains one pharmacy-related key: `pharmacy`, described as a navigation capability.
- The hosted `role_permissions` mapping grants that single `pharmacy` key to global roles `admin`, `pharmacist`, and `system_superuser`. There are no separate dispatch, receive, transfer-review or transfer-exception capabilities in the inspected permission catalogue.
- `user_roles` assigns global application roles to users; it does not bind those roles to a facility.

### Design consequence

The existing permission is sufficient to expose the pharmacy workspace but is not sufficient authorization for stock movement between facilities. Do not reuse `pharmacy` as a dispatch or receive grant, and do not infer facility-scoped authority from a global `pharmacist` role.

A future permission model should explicitly bind the authenticated principal to a facility and capability, with distinct operations for at least source dispatch, destination receipt, independent review/exception resolution, and read access to each side of the transfer. The database must enforce both facility bindings and transfer-state transitions; hiding UI actions is not an authorization control.

This remains a design gate, not a schema change. No permissions, roles, memberships, grants, policies, rows or migration history were changed.
