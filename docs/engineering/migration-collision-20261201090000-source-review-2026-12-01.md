# Cross-branch 20261201090000 migration source review — 2026-12-01

## Scope

Reviewed the two distinct SQL files sharing version `20261201090000`:

- Main-only: `20261201090000_enable_specialist_clinical_result_review.sql`
  - Blob: `5a07b9f379a3b3d253043eeede8bc8bfc5a6539e`
  - 10,631 bytes; explicit `BEGIN` present.
- Governance-branch-only: `20261201090000_enforce_same_facility_transfusion_witness.sql`
  - Blob: `be661401058a738d3ac371d9ebc5c1636f3b723c`
  - 10,625 bytes; no explicit `BEGIN`/ `COMMIT` in the file.

The contents are not duplicates and must not be conflated.

## Specialist clinical result review migration

Defines four SECURITY DEFINER RPCs:

- `get_clinician_imaging_results(integer)`
- `get_clinician_lab_results(integer)`
- `acknowledge_imaging_result(uuid)`
- `acknowledge_lab_result(uuid)`

It adds authenticated-only EXECUTE grants after revoking PUBLIC/anon access, and inserts role-permission pairs for physiotherapist, ophthalmologist, dentist and dietician.

Observed schema dependencies include imaging orders, lab orders/results, lab test groups and group items, patients, encounters, profiles, diagnoses and role_permissions. The migration refers to the four specialist role enum values. A prior main-branch migration, `20261013161848_add_specialist_app_roles.sql`, adds those enum values in an isolated migration; this is an ordering prerequisite for a clean replay.

The RPCs include facility lineage checks using the order/encounter/patient facility and `current_user_has_facility_access`. They still require runtime RLS, cross-facility denial and acknowledgement authorization tests using actual authenticated roles.

## Transfusion witness migration

Defines three functions:

- `guard_transfusion_record_integrity()` — trigger function enforcing consent, blood-unit identifier, compatibility verification, distinct witness, same-facility attribution and reaction documentation.
- `verify_transfusion_record(uuid, uuid)` — SECURITY DEFINER verification RPC; checks actor and witness role/membership and writes a system audit event.
- `get_transfusion_verification_context(uuid)` — SECURITY DEFINER RPC returning eligible witnesses for the patient's facility.

Observed dependencies include `transfusion_records`, `patients`, `facility_memberships`, `user_roles`, `profiles`, `app_role`, `has_role` and `record_system_audit`. It expects the transfusion record to expose patient/facility/status, consent, unit identifier, compatibility, witness/administerer and reaction fields.

The trigger guard is not declared SECURITY DEFINER and the migration revokes direct EXECUTE from PUBLIC/anon/authenticated; its behavior must be tested as a trigger under the real application roles and RLS. The two RPCs are SECURITY DEFINER and explicitly grant EXECUTE to authenticated after revoking PUBLIC/anon. Validate fixed search_path behavior, actor identity from auth.uid(), witness eligibility, same-facility checks and audit output.

## Collision assessment

The two files define distinct workflow capabilities and do not share the same top-level target tables or function names based on this source scan. That does **not** establish that either can be reordered or applied independently: both rely on earlier shared HIMS schema, role and helper objects, and their full dependency graph must be tested against the canonical bootstrap.

The shared timestamp is an identity collision, not a reason to discard either feature. Do not arbitrarily rename, delete or merge either file. Establish whether either version was applied in any environment, obtain provenance, then prepare a reviewed forward-only version assignment for any not-yet-deployed source. The hosted ledger snapshot ends at `20261026141054`, but that alone does not rule out deployment in another environment.

## Required validation

1. Verify exact table/column definitions and helper signatures in the canonical bootstrap.
2. Confirm role enum and role-permission dependencies are ordered before the specialist RPC migration.
3. Test both migrations in isolated PostgreSQL against a clean bootstrap, including authenticated and cross-facility cases.
4. Test the transfusion trigger with real RLS/role contexts and verify that the revoked direct EXECUTE grant does not interfere with trigger execution.
5. Test the specialist result RPCs with all intended roles, empty/legacy facility attribution, and cross-facility denial.
6. Decide version identity only after checking every known deployment ledger, then preserve both source files and update the forward-only inventory.

## Safety

This is a static source/dependency review, not an approval to replay either migration. No SQL was changed or executed; no database or migration ledger was modified.
