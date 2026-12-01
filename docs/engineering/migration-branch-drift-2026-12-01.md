# Migration branch drift inventory — 2026-12-01

## Scope and method

Compared the complete recursive Git trees for `main` and `chore/forward-only-migration-governance` and filtered `supabase/migrations/*.sql`. This is a filename/blob inventory, not a SQL semantic review or deployment record.

## Inventory

| Measure | `main` | Governance branch |
|---|---:|---:|
| SQL migration files | 653 | 668 |
| Duplicate timestamp groups within branch | 21 | 21 |

Across the two trees:

- 16 migration paths exist only on the governance branch.
- 1 migration path exists only on `main`.
- All 652 common paths have identical Git blob IDs; no same-path SQL body difference was found.
- The branch-only and main-only migrations share one timestamp: `20261201090000`. They are distinct files and distinct SQL bodies. Combining both trees without a deliberate disposition would introduce a **22nd duplicate migration timestamp group**.

## Governance-branch-only migrations

These 16 SQL files are present on `chore/forward-only-migration-governance` and absent from `main`:

1. `20261127100100_harden_laboratory_panel_table_privileges_and_timestamp_trigger.sql`
2. `20261127100200_restore_nursing_handover_ward_link.sql`
3. `20261127100300_fix_pharmacy_workspace_admin_facility_scope.sql`
4. `20261127100400_fix_department_queue_facility_scope.sql`
5. `20261127100500_fix_operational_workspace_facility_scope.sql`
6. `20261127100600_fix_acute_clinical_lifecycle_facility_scope.sql`
7. `20261127100700_fix_billing_window_special_form_qualification.sql`
8. `20261127100800_harden_active_dashboard_role_search_path.sql`
9. `20261127100900_restrict_unassigned_pharmacy_stock_to_platform_superuser.sql`
10. `20261127101000_fix_canteen_patient_order_facility_scope.sql`
11. `20261127101100_fix_admission_workspace_facility_scope.sql`
12. `20261127102000_reconcile_clinical_module_foreign_keys.sql`
13. `20261127103000_lock_nursing_lifecycle_table_writes.sql`
14. `20261127104000_harden_patient_audit_privacy_and_facility_access.sql`
15. `20261201090000_enforce_same_facility_transfusion_witness.sql`
16. `20261201100000_harden_public_table_privilege_defaults.sql`

## Main-only migration and cross-branch collision

The following file is present on `main` and absent from the governance branch:

- `20261201090000_enable_specialist_clinical_result_review.sql`

This shares version `20261201090000` with the governance-branch-only transfusion-witness migration. The two names must not be resolved by renaming one arbitrarily or by merging both into the active migration directory. Establish intended deployment scope, dependencies, source provenance and any existing ledger state first. If both changes are required, assign a new forward version to one only through a reviewed, non-destructive migration plan; do not rewrite an already deployed version.

## Relationship to the hosted ledger

The saved hosted ledger snapshot contains 417 unique versions, with latest version `20261026141054`. Therefore, the 16 governance-branch-only files are newer repository candidates, not evidence that the hosted ledger has applied them. The inventory does not establish whether they were applied in another environment.

## Required disposition

1. Keep PR #444 draft and do not merge it wholesale.
2. Review each of the 16 branch-only migrations against its caller/RPC, table schema, facility isolation, grants, RLS policies and current canonical objects.
3. Resolve the cross-branch `20261201090000` identity conflict before any combined migration tree can be considered valid.
4. Retain the main-only specialist clinical result review change; review its dependencies independently rather than silently dropping it from the governance branch.
5. Re-run migration identity and forward-only CI after a reviewed branch reconciliation.
6. Only then build separate disposable-database tests for a fresh bootstrap and an existing-install upgrade.

## Safety

This inventory changed no migration SQL, did not rename or delete any migration, and did not modify any database or hosted migration ledger. It is not an approval to execute any of the listed files.


## Static source-surface inventory of the branch delta

A read-only lexical scan of the 16 branch-only SQL files and the one main-only SQL file found:

- No `CREATE TABLE` statements in these 17 files.
- 15 `ALTER TABLE` statements across three branch-only files (nursing ward linkage, clinical-module foreign keys, and patient-audit privacy).
- Nine branch-only files contain SECURITY DEFINER function definitions or alterations.
- Thirteen branch-only files contain GRANT/REVOKE statements.
- The branch-only files include facility-scope RPC changes for pharmacy, department queue, canteen patient orders and admissions; privilege restrictions for nursing, laboratory panels and public-table defaults; and a transfusion verification/witness integrity change.
- The main-only specialist clinical result review migration also defines SECURITY DEFINER functions and changes function grants.

This scan is a lexical inventory only. It does not parse PL/pgSQL, prove that every function is facility-safe, validate function ownership/ACLs, or execute any SQL. The 15 ALTER TABLE operations and the SECURITY DEFINER/grant changes require object-by-object review against the target schema and actual caller paths. The two 20261201090000 migrations must be evaluated as distinct features; do not drop either simply to make the timestamp unique.

No migration SQL was modified or applied.
