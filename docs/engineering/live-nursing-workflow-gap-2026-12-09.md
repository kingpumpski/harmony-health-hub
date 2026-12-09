# Live nursing workflow schema and ACL gap — 2026-12-09

## Executive finding

The hosted database currently has a nursing-handover RPC whose INSERT references `nursing_shift_handovers.ward_id`, but the live table does not contain that column or its canonical FK. The same live table and `nursing_care_plans` also retain authenticated direct-write privileges, despite the repository's later forward-only lockdown migration.

This is a confirmed live workflow defect and privilege-boundary gap from read-only catalog inspection. It is not evidence that unauthorized data has been accessed or changed.

## Live catalog evidence

Read-only checks against the hosted Supabase project `ygqoptvezotdqhtimdkr` returned:

| Check | Live result |
|---|---|
| `nursing_shift_handovers.ward_id` column | Missing |
| Canonical FK to `ward_units(id)` with `ON DELETE SET NULL` | Missing |
| `create_nursing_shift_handover` RPC | Present; SECURITY DEFINER; empty search_path |
| Authenticated EXECUTE on handover RPC | Granted |
| Anon EXECUTE on handover RPC | Denied |
| Authenticated direct INSERT/UPDATE/DELETE on handovers | All granted |
| Authenticated direct INSERT on care plans | Denied |
| Authenticated direct UPDATE/DELETE on care plans | Granted |
| Anon table privileges on both nursing tables | Present |
| RLS on both nursing tables | Enabled |
| Permissive role-based ALL policies | Present on both tables |

The live handover function inserts `ward_id` into `public.nursing_shift_handovers`. Because the column is absent, the function's INSERT path is not compatible with the current table definition. The facility-aware role checks and pinned search_path in the function are present, but they do not repair the missing column.

The live RLS policies include restrictive facility SELECT guards and permissive ALL policies for authenticated clinical roles. RLS alone does not remove direct DML privileges; the table grants must also be revoked.

## Existing forward-only repair sequence

The repository already contains the intended ordered repair:

1. `20261127100200_restore_nursing_handover_ward_link.sql`
   - Adds nullable `ward_id`.
   - Validates or creates the FK to `ward_units(id)` with `ON DELETE SET NULL`.
   - Validates or creates the supporting index.
   - Fails closed if an existing named FK/index has an incompatible definition.
2. `20261127103000_lock_nursing_lifecycle_table_writes.sql`
   - Revokes all privileges from PUBLIC, anon and authenticated on both nursing lifecycle tables.
   - Restores authenticated SELECT only; RLS continues to control row visibility.

Both versions are later than the hosted ledger's current latest version, `20261026141054`, and neither appears in the hosted migration ledger. The schema repair must run before the ACL lockdown; the source contract now explicitly enforces this order.

## Existing validation

- Source contract: `scripts/nursing-direct-write-lockdown-contract.mjs`.
- Database contract: `supabase/tests/database/nursing_direct_write_access_contract.sql` (17 assertions).
- The database contract checks RLS, authenticated read-only table access, anon denial, SECURITY DEFINER/search_path properties, approved RPC execution, ward column/FK, and elevated table privileges.

The pgTAP contract has not been run against the hosted database. It must be run in an isolated PostgreSQL/Supabase replay environment after migration identity and ordering blockers are resolved.

## Required sequence and safeguards

1. Preserve the existing hosted data and migration ledger.
2. Resolve the active duplicate-version gate and canonical baseline/provenance blockers.
3. Validate both migrations together against a disposable PostgreSQL 17 database with the current live table/policy/grant shape.
4. Run the 17-assertion pgTAP contract and nursing application source contracts.
5. Review any remaining role, facility, and RPC dependencies.
6. Only then schedule the ordered forward-only migrations through the approved deployment process.

No hosted DDL, ACL changes, migration apply, reset, or replay were performed for this report.
