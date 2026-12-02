# Migration collision source review: 20260929203000

Reviewed 2026-12-02 against the governance-branch source chain.

## Distinct operations

- `20260929203000_active_dashboard_role_context.sql` derives `get_role_dashboard_summary_for_role(text)` from the existing no-argument dashboard function. It adds a requested-role branch that requires the requested role to be present in `user_roles`, preserves the no-argument primary-role compatibility function, and grants the new RPC to authenticated while revoking PUBLIC/anon.
- `20260929203000_harden_security_definer_read_workspace_paths_batch6.sql` changes only the search_path of 14 existing read/workspace functions. It does not create/replace functions, change signatures, or alter grants.

The 14-function list does not overlap the new active-role dashboard RPC. The source review therefore finds no same-object DDL conflict between these same-version files; preserve both.

## Follow-up and security contract

The later `20261127100800_harden_active_dashboard_role_search_path.sql` verifies that the active-role RPC exists, remains SECURITY INVOKER, returns jsonb, and retains the requested-role membership predicate before pinning its search_path to `pg_catalog, public` and reasserting authenticated-only EXECUTE.

Added `scripts/migration-20260929203000-collision-contract.mjs` to guard the separation, the 14-function batch inventory, requested-role membership, and the later dashboard function catalog/ACL/search_path assertions.

## Limits and disposition

This is source-level partial-order evidence only. It does not prove either historical file was applied to the hosted database or that the 14 referenced function signatures exist at the point of execution in the canonical bootstrap. Hosted migration identity, function catalog, effective grants, and clean/upgrade replay remain unverified. Preserve both files; do not rename, delete, merge, or infer execution order from timestamps. No hosted Supabase changes or PostgreSQL replay were performed.
