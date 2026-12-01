# ACL collision follow-up — 2026-12-01

## Decision

The two files sharing version `20260912250000` are a sequential hardening pair, not competing alternatives:

1. `20260912250000_lab_direct_write_lockdown.sql` revokes the temporary authenticated laboratory write grants and anon EXECUTE on laboratory workflow RPCs.
2. `20260912250000_reconciliation_finalization.sql` repeats the laboratory revocations, extends authenticated DML revocations to additional HIMS tables, and explicitly preserves authenticated SELECT.

The compatibility migration `20260912205000_clinical_write_compatibility.sql` grants authenticated UPDATE on `lab_orders` and INSERT/UPDATE on `lab_results`. The laboratory lockdown is therefore a required later restriction, not a redundant duplicate. Git ancestry/order evidence and the SQL dependency are consistent with lockdown before finalization.

## Application caller review

The current application paths inspected on the PR branch use server-side workflow RPCs:

- `src/pages/NursingHandover.tsx`: creates through `create_nursing_shift_handover`; acknowledges through `acknowledge_nursing_handover`.
- `src/pages/ClinicalOperations.tsx`: creates care plans through `create_nursing_care_plan`.
- `supabase/functions/ai-clinical-assist/index.ts`: reads handover context; no direct handover mutation.
- No direct PostgREST INSERT/UPDATE/UPSERT/DELETE against these two nursing tables was found in those inspected callers.

The care-plan review RPC is defined in an early migration, but no live caller was found in the inspected UI paths; the live catalog review previously found that RPC absent. The current UI therefore does not depend on that RPC for an update path.

## Runtime ACL drift and forward repair dependencies

The read-only hosted catalog reviews show the broad candidate's nursing revocations are not fully reflected in the live ACL:

- `nursing_care_plans`: authenticated UPDATE and DELETE remain granted.
- `nursing_shift_handovers`: authenticated INSERT, UPDATE and DELETE remain granted.
- The broader public-table audit also found broad anon grants on many tables. RLS is enabled, and the sampled nursing policies do not target anon; the grants are unnecessary exposure, not proof of anonymous row access.

The later forward-only repair `20261127103000_lock_nursing_lifecycle_table_writes.sql` revokes table privileges from PUBLIC, anon and authenticated on both nursing tables, then restores authenticated SELECT only. It is a separate forward repair, not a rewrite of the historical collision.

That repair depends on `20261127100200_restore_nursing_handover_ward_link.sql`, which adds nullable `ward_id`, validates its FK to `ward_units(id)` with `ON DELETE SET NULL`, and creates a supporting index. The handover RPC inserts this field and validates patient-facility and ward-facility agreement. The schema repair sorts before the ACL lockdown.

## Added regression coverage

- Expanded `scripts/migration-20260912250000-acl-contract.mjs` to pin the temporary compatibility grants, the sequential revocations, the forward nursing repair, ward-link prerequisite, hardened RPC signatures, and inspected application callsites.
- Added `supabase/tests/database/nursing_direct_write_access_contract.sql` to verify RLS remains enabled, authenticated SELECT remains available, direct authenticated/anon DML is denied, and the nursing workflow RPCs remain SECURITY DEFINER, authenticated-executable, anon-denied, and search-path pinned.
- Registered the database contract as a required asset in `scripts/migration-contract.mjs`; it will execute in the existing disposable database test stage after a clean replay becomes possible.

## Remaining limits

This source review materially narrows the ACL ambiguity but does not clear the duplicate timestamp. The actual hosted effective ACL must be rechecked after the approved forward migration is applied, and the new SQL database contract has not run because duplicate migration identities still stop PostgreSQL startup/replay. The current candidate does not comprehensively remove anon grants from every table listed in the broad finalization set; that broader ACL work requires its own table-by-table policy/caller assessment.

No hosted database changes, DDL/DML, migration applications, or resets were performed. The two historical migration files remain unchanged.
