# Supabase security and performance advisor triage — 2026-12-09

## Scope and interpretation

This note records a read-only snapshot of Supabase security, performance and health advisors and correlates the most significant findings with live PostgreSQL catalog state. Advisor findings are signals for review, not automatic authorization to revoke functions, change Auth settings, or drop indexes.

Project status at review: `ACTIVE_HEALTHY`; PostgreSQL `17.6.1.166`.

## Security findings

| Advisor | Count | Triage |
|---|---:|---|
| Authenticated-executable SECURITY DEFINER functions | 279 | Review function-by-function; not a count of confirmed vulnerabilities |
| SECURITY DEFINER functions with mutable search_path | 1 | `public.ensure_updated_at()`; a forward-only pin migration already exists |
| RLS enabled without policies | 2 | `lab_test_groups`, `lab_test_group_items`; RLS default-denies client row access |
| Leaked-password protection disabled | 1 | Auth configuration action required; no setting was changed |

### SECURITY DEFINER review

Catalog query results for the 279 advisor-flagged functions:
- 279 have function-level pinned search_path.
- 279 deny anon EXECUTE; none of the 279 were anon-executable.
- 275 reference `auth.uid()`.
- 244 reference `has_role()`.
- 32 reference `has_facility_access()`.
- 16 reference `auth.jwt()`.
- Two wrappers had no obvious inline auth predicate under a deliberately simple source scan. Both delegate to guarded functions:
  - `create_lab_test_catalogue_item_with_sample_quantity(...)` delegates to `create_lab_test_catalogue_item_with_parameters(...)`, which requires a non-null authenticated UID and catalogue-create permission.
  - `create_ward_unit(text,text,text,text)` delegates to the five-argument implementation, which checks authentication, administrator role, active facility and facility access.

These two wrappers are not classified as vulnerabilities on the basis of the heuristic scan. Their delegated checks and grants were inspected. A complete review still needs dependency/call-graph coverage and regression tests.

### Mutable search_path

Live `public.ensure_updated_at()` has no function-level configuration. Two forward-only source migrations address this:
- `20261127100100_harden_laboratory_panel_table_privileges_and_timestamp_trigger.sql`
- `20261208120000_pin_ensure_updated_at_search_path.sql`

Both pin an empty search_path. Neither version is part of the currently verified hosted migration ledger. They must be ordered and replayed safely after the migration gates; no live change was made.

### RLS tables without policies

The two tables are intended to be accessed through facility-scoped panel RPCs, not direct PostgREST access. The live catalog nevertheless shows broad anon/authenticated table grants. With no policies, RLS currently denies client row access. The existing forward migration `20261127100100` revokes those grants; validate and schedule it only after baseline and chronology reconciliation.

### Leaked password protection

Supabase Auth reports leaked-password protection disabled. This is an Auth configuration setting rather than a SQL migration. It should be reviewed and enabled through the approved Auth configuration process, with an explicit rollout/communication plan. No Auth setting was changed in this work.

## Performance findings

| Advisor | Count | Disposition |
|---|---:|---|
| Unused indexes | 429 | Do not drop without workload, retention-window and query-plan evidence |
| Multiple permissive RLS policies | 12 | Review for logical overlap and per-row evaluation cost |
| RLS auth initialization-plan opportunities | 4 | Optimize policy expressions with stable scalar subqueries after semantic tests |
| Unindexed foreign keys | 4 | Add only after verifying workload and index coverage |
| Duplicate indexes | 1 | Verify exact index definitions, dependencies and write costs before removal |

The four unindexed FK findings involve:
- `hr_employees.archived_by`
- `lab_result_attachments.uploaded_by`
- `lab_test_group_items.test_id`
- `lab_test_groups.created_by`

The duplicate-index finding is on `lab_result_attachments`: `idx_lab_result_attachments_lab_result_id` and `lab_result_attachments_result_idx`. No index was dropped or created.

## Health

The Supabase health advisor returned no lint findings at the time of this review. This is not a guarantee of application-level availability or correctness.

## Platform maintenance

The project reports PostgreSQL 17.6.1.166. Supabase's 2026-09-25 release note describes PostgreSQL 17.11 and 15.19 minor upgrades with security fixes and possible action for selected extensions/indexes. Confirm the project's managed upgrade schedule and extension/index impact with the platform owner; do not run a manual upgrade as part of migration reconciliation.

## Required sequence

1. Complete migration identity, duplicate-version and canonical-baseline gates.
2. Finish targeted SECURITY DEFINER review, including the remaining functions not covered by the simple pattern scan.
3. Validate and schedule the existing search_path and laboratory privilege forward migrations.
4. Review Auth leaked-password protection and coordinate a controlled settings change.
5. Run policy semantic tests before consolidating permissive policies or optimizing RLS expressions.
6. Establish workload evidence before changing indexes.
7. Re-run advisors and application/database contracts after approved changes.

No production DDL, grants, policies, function definitions, Auth settings or indexes were modified.
