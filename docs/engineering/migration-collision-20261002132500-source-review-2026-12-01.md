# Migration collision source review: 20261002132500

Reviewed on 2026-12-01 against the governance branch source tree. This is a source review only; it does not establish hosted execution identity or runtime catalog state.

## Colliding sources

- `20261002132500_patient_hub_read_rpc_get_compatibility.sql`
- `20261002132500_pharmacy_global_category_edit.sql`

The files address separate objects and workflows. No same-object DDL collision was found in the two sources. Preserve both historical files; do not rename, delete, merge, or infer their hosted execution order from the shared timestamp.

## Patient Hub GET compatibility source

The Patient Hub migration changes six existing RPCs to `STABLE` so the frontend's PostgREST GET requests can invoke them:

- `get_patient_appointments(uuid, integer)`
- `get_patient_admission_history(uuid)`
- `get_patient_hub_clinical_snapshot(uuid)`
- `get_patient_current_treatment_snapshot(uuid, uuid)`
- `get_patient_bmi_context(uuid)`
- `get_attending_patient_history(uuid, uuid)`

This is a volatility/HTTP-method compatibility change, not an authorization grant by itself. The migration does not add facility checks, role checks, or function EXECUTE grants. Subsequent source migrations provide additional protections for selected functions: Patient Hub directory/profile scoping, search-path and EXECUTE hardening for three read RPCs, and later clinical-snapshot facility/role checks. The attending-history reader also has a separate later facility-context implementation reviewed in the AI provenance/attending-history source review.

Important remaining verification:
- Confirm the final definitions of all six functions after every later `CREATE OR REPLACE` migration. A later replacement can change volatility attributes, so the original `STABLE` change alone is not proof that all six remain GET-compatible.
- Verify `provolatile`, `prosecdef`, `proconfig`, and effective EXECUTE ACLs in the final PostgreSQL catalog.
- Verify each function's final role and patient/facility authorization independently; `STABLE` does not provide row-level security inside a SECURITY DEFINER body.
- Exercise GET and POST behavior through PostgREST in a disposable database after clean replay and upgrade replay.

## Pharmacy global-category source

The pharmacy migration replaces older `update_pharmacy_inventory_item` overloads, adds `assign_unattributed_pharmacy_inventory(uuid,text)`, and defines a 16-argument inventory update RPC with the category argument defaulted to NULL.

The inventory update:
- Requires an authenticated user with one of the enumerated pharmacy/admin roles or catalogue-create permission.
- Requires an active facility and updates only an active inventory row in that facility.
- Updates the linked `medication_catalogue.category` when a category is supplied. This catalogue is shared/global in the surrounding pharmacy architecture, while stock rows are facility-owned; this distinction is the intended design reflected by the migration name and comment.
- Writes an audit event for the inventory update.
- The legacy-stock assignment requires an administrator role, active facility, and a reason of at least ten characters; it only assigns active unattributed stock and records an audit event.

The migration revokes PUBLIC/anon execution and grants authenticated execution on the new RPCs. Later migration `20261005110300_remove_ambiguous_pharmacy_inventory_overloads.sql` removes two additional legacy overload signatures; it does not remove the 16-argument function introduced here.

Remaining verification:
- Confirm no frontend or RPC callers still depend on the removed legacy signatures.
- Confirm the final function signature is unambiguous through PostgREST, especially with defaulted trailing arguments.
- Verify the shared category update is an intentional catalogue-wide operation and that the catalogue update is protected by the expected RLS/authorization model.
- Test concurrent stock updates, duplicate base-catalogue constraints during legacy assignment, audit failure atomicity, and facility isolation in disposable PostgreSQL.

## Disposition

`ordered_partial_order_review`: retain both migrations as separate historical sources. The shared timestamp remains unresolved for hosted migration identity/provenance. Validate the final effective function definitions, volatility, search paths, grants, and pharmacy catalogue/stock RLS before authorizing replay. No hosted Supabase migration or ledger change was made as part of this review.
