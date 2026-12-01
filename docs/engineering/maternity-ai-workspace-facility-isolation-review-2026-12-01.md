# Maternity and AI workspace facility isolation review — 2026-12-01

## Scope

Reviewed the duplicate timestamp pair:

- `20260912021000_attending_patient_history_summary.sql`
- `20260912021000_global_hims_operations.sql`

Also traced the later definitions and facility controls for the maternity and operational workspace RPCs:

- `20260918100000_maternity_read_workspace.sql`
- `20260920094000_maternity_workspace_read_consistency.sql`
- `20261004250000_harden_maternity_operational_workspace_search_paths.sql`
- `20260930016000_extend_specialty_nursing_pharmacy_ai_facility_attribution.sql`
- `20261006113000_reconcile_platform_admin_workspace_context.sql`
- `20261013133000_reconcile_operational_workspace_role_resolution.sql`

This is a static ordered-source review. It is not a live database catalog inspection or authenticated runtime test.

## Duplicate timestamp disposition

The two `20260912021000` files establish separate feature scopes:

- Attending history defines a read-only clinical-history RPC.
- Global HIMS operations establishes facility configuration, system audit logging, and maternity episode/observation tables plus their initial policies.

No same-name table or function replacement was found between these two migration files. Their timestamp collision must still be resolved by the existing provenance/order process; neither file should be deleted or arbitrarily renumbered.

## Finding A — maternity workspace SECURITY DEFINER reader omitted facility scope

The later effective `public.get_maternity_workspace(integer,uuid)` definition in `20261004250000` is SECURITY DEFINER and checks a broad clinical role, but its episode and observation queries do not filter by the caller's active facility. It joins patients for existence/lineage only. The later facility migration `20260930016000` adds `facility_id`, an extended facility-lineage trigger, and a restrictive SELECT policy to `maternity_episodes`; however, a SECURITY DEFINER function running with its owner's privileges does not rely on that caller's RLS boundary. The workspace RPC therefore needs its own explicit facility predicate.

**Disposition: confirmed source-level tenant-isolation defect.**

## Finding B — AI operational workspace metadata query omitted facility scope

The final source definition of `get_operational_workspace(text,integer)` in `20261013133000` applies active-facility filters to several operational branches. Its `ai_clinical` branch, however, aggregates AI sessions by creation time without joining the patient or checking `ai_clinical_sessions.facility_id`. The underlying table has facility attribution and restrictive RLS from `20260930016000`, but this SECURITY DEFINER workspace RPC must enforce its own facility scope.

The current projection is metadata-only (session ID, specialist, state, review state, creation time and model identifiers), not the full patient chart. Nevertheless, it exposes cross-facility clinical session identifiers and model/review metadata and should be constrained consistently with the other workspace branches.

**Disposition: confirmed source-level tenant-isolation defect in the AI workspace branch.**

## Forward correction added

Added `20261201120000_scope_maternity_and_ai_workspaces_by_facility.sql`:

1. Replaces `get_maternity_workspace` with an explicit active-facility boundary. It requires patient and episode facility IDs to agree, excludes unresolved facility attribution, scopes both episode and observation results, checks an explicitly requested episode against the same boundary, and preserves the bounded limit.
2. Uses a fail-closed source-anchor patch to update only the AI session query inside `get_operational_workspace`. It requires the expected SQL fragment to occur exactly once, then joins patients, rejects unresolved/mismatched facility lineage, and applies the active-facility/platform-admin context. It does not rewrite the unrelated workspace branches.
3. Reasserts authenticated-only RPC execution for both workspace functions and pins the maternity function's search_path to an empty path.

Added `scripts/maternity-ai-workspace-facility-contract.mjs` and `supabase/tests/database/maternity_ai_workspace_facility_contract.sql`. The Node contract is wired into `npm run test:migration-parity`; the database contract checks the effective function definitions and RPC execution grants.

## Validation status

The committed SQL, source contract, database contract and package-script wiring were inspected directly from the branch. All ten source-level checks performed during this review passed.

The Node script itself has not been executed in a repository checkout, and the pgTAP database contract has not been run. A disposable PostgreSQL clean-bootstrap and existing-install upgrade are still required. Test same-facility allow, cross-facility deny, unresolved-facility deny, and platform-admin selected/unselected facility behavior.

## Safety and disposition

- `20260912021000` duplicate pair: distinct source scopes; preserve both pending historical identity resolution.
- Maternity workspace: forward correction added; runtime validation pending.
- AI operational workspace branch: forward correction added; runtime validation pending.
- No historical migration was modified, deleted, or renumbered.
- No production database, hosted migration ledger, or live patient data was changed.
