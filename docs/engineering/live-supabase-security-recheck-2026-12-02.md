# Live Supabase security recheck — 2026-12-02

## Scope and safety

- Project: `harmony-health-hub`
- Project reference: `ygqoptvezotdqhtimdkr`
- Status at inspection: `ACTIVE_HEALTHY`
- PostgreSQL: `17.6.1.166`
- Observation window: 2026-12-02 13:10–13:11 UTC
- Method: read-only project metadata, migration-ledger, catalog SQL, and Supabase security-advisor queries.

No DDL, DML, migration apply, migration repair, Auth configuration change, or production data change was performed.

## Migration ledger

The linked project currently reports 417 migration rows and 417 unique versions. The earliest entry is `20260916002251 canonical_remote_schema`; the latest is `20261026141054 reconcile_lab_catalogue_sample_quantity_rpc`.

The forward-only candidate migrations dated 2026-11-27 through 2026-12-02 are not recorded in this hosted ledger. They remain staged candidates and must not be described as deployed.

## Confirmed live findings

A read-only catalog query returned:

| Check | Live result |
|---|---:|
| `lab_test_groups` / `lab_test_group_items` policies | 0 |
| Client table-grant rows to `anon` / `authenticated` on those tables | 28 |
| `public.ensure_updated_at()` function-level configuration | none |
| SECURITY DEFINER functions with no function-level configuration | 0 |

The zero-policy state is consistent with the intended RPC-only access design only if direct table privileges are also absent. The 28 client grant rows therefore remain a real exposure to close; the advisor independently reports both laboratory tables as RLS-enabled with no policies.

The function-level configuration result confirms that the staged empty-search-path correction for `public.ensure_updated_at()` has not reached the hosted database.

## Security advisor snapshot

Observed at 2026-12-02 13:10:46 UTC:

| Advisor finding | Severity | Count | Disposition |
|---|---|---:|---|
| RLS enabled, no policy | INFO | 2 | Review against the intended RPC-only panel access model; do not add broad policies. |
| Function search path mutable | WARN | 1 | Targeted correction is staged in the forward-only migration below. |
| Authenticated SECURITY DEFINER callable | WARN | 279 | Review function-by-function for auth, role, facility, ownership, search_path and caller requirements. Do not blanket-revoke EXECUTE. |
| Leaked password protection disabled | WARN | 1 | Supabase Auth configuration action; not a SQL migration. Enable only through an authorized Auth settings change and verify the resulting setting. |

The 279 authenticated SECURITY DEFINER findings are an advisor inventory, not proof that all 279 functions are exploitable. Many are intentional application RPCs. Existing source and catalog contracts must be used to distinguish expected RPC access from unintended exposure.

## Existing forward-only candidates and contracts

The current draft governance branch already stages the following relevant corrections:

- `20261127100100_harden_laboratory_panel_table_privileges_and_timestamp_trigger.sql`: revokes direct client privileges on the two laboratory panel tables and pins `ensure_updated_at()` to an empty search path.
- `supabase/tests/database/laboratory_panel_access_contract.sql` and `laboratory_panel_access_model_contract.sql`: assert no direct client table grants, RLS retention, and authenticated-only RPC access.
- `supabase/tests/database/ensure_updated_at_search_path_contract.sql`: asserts the fixed empty search path.
- `20261202100000_minimize_clinical_change_audit_payloads.sql`: replaces full clinical row snapshots in audit payloads with changed-field names and preserves the six trigger attachments.
- `20261202110000_restore_service_order_rpc_only_write_boundary.sql`: removes the legacy direct UPDATE policy and authenticated table UPDATE grant while retaining lifecycle RPCs.
- `20261202120000_harden_reports_center_submission_rpc.sql`: pins the submission RPC search path, removes PUBLIC/anon execution and restores authenticated execution.

Each candidate has a corresponding database contract in `supabase/tests/database/`. These are source and replay candidates only until the migration identity gate clears and clean disposable-database replay succeeds.

## Required next actions

1. Recover and verify the historical migration sources and resolve all 21 repository duplicate-version groups without renaming or deleting historical SQL speculatively.
2. Run the complete migration identity preflight, then clean PostgreSQL 17/Supabase replay and all database contracts on a disposable environment.
3. Review the 279 SECURITY DEFINER findings by function and caller, retaining legitimate role/facility-scoped RPCs.
4. Apply the targeted laboratory privilege and trigger search-path correction only through the approved forward-only deployment process after replay and review.
5. Enable Supabase Auth leaked-password protection through the authorized Auth configuration path, then record verification.
6. Re-run security and performance advisors and compare against this dated snapshot.

## Gate

Migration reconciliation remains **blocked**. The production ledger is unchanged. This report is evidence of the live state at the observation time, not approval to deploy the staged migrations or to alter production configuration.

## SECURITY DEFINER catalog clarification — 2026-12-02 13:12 UTC

A follow-up read-only catalog query separated function search-path configuration from the advisor's authenticated-execution warning:

| Catalog measure | Live result |
|---|---:|
| Public SECURITY DEFINER functions | 313 |
| Distinct function names (overloads included) | 310 |
| Executable by authenticated | 279 |
| Executable by anon | 0 |
| SECURITY DEFINER functions with no function-level configuration | 0 |

All 313 SECURITY DEFINER functions have an explicit function-level search_path setting. Configuration distribution:

| Function search_path | Functions | Authenticated executable |
|---|---:|---:|
| Empty search_path (`search_path=""`) | 208 | 195 |
| `pg_catalog, public` (unquoted setting) | 89 | 69 |
| Quoted `pg_catalog, public` setting | 16 | 15 |

Therefore the advisor's 279 warning count is specifically an authenticated EXECUTE exposure inventory, **not** 279 functions with mutable search_path. None of the 313 SECURITY DEFINER functions is executable by anon according to the role privilege checks. The separate mutable-search-path warning remains the single non-SECURITY-DEFINER trigger function `public.ensure_updated_at()`.

This does not establish that the 279 authenticated RPC grants are all safe: each function still needs review of its body, caller authorization, facility/tenant boundary, object ownership checks, and intended application caller. Do not revoke these grants in bulk. The 89 + 16 functions using `pg_catalog, public` are explicitly configured but should be reviewed for object qualification and shadowing risk; this is not equivalent to an unset search_path.
