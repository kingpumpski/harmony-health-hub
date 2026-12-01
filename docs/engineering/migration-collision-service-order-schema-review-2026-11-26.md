# Service-order migration shape conflict and dashboard source guard — 2026-11-26

## Scope

Static review of repository SQL on the PR branch. No database was queried or changed. This report does not establish which duplicate migration was applied in any hosted environment.

## Canonical service-order shape

The original migration `20260911004959_e283cf8c-f6e8-4347-b4c0-689d591d33e4.sql` creates `public.service_orders` with a `status` column (initial default `pending_payment`).

The later lifecycle migration `20260911233000_phase2_service_order_payment_gating.sql` standardizes that same `status` column, including the `pending_payment_approval`, `released`, `in_progress`, `completed`, and `cancelled` states. It adds other lifecycle fields but does not replace the canonical state column.

The later hardening migration `20260916100000_harden_service_order_override_and_release_contract.sql` explicitly says it does not introduce `payment_status` or `fulfillment_status`; its RPCs use `service_orders.status`. The role dashboard migration `20260929200000_role_dashboard_kpi_cleanup.sql` also queries `service_orders.status`.

## Conflicting duplicate migration

The colliding file `20260912162000_hims_workflow_completion.sql` declares `CREATE TABLE IF NOT EXISTS public.service_orders` with a different shape: `payment_status` and `fulfillment_status`, but no `status`. It then creates an index on `(payment_status, fulfillment_status)` and installs a trigger function that reads/writes `NEW.fulfillment_status`.

This is not a harmless alternate declaration:

- **If the canonical table already exists**, `CREATE TABLE IF NOT EXISTS` does not add the alternate columns. The following index creation references missing columns and should stop the migration. If execution progressed through any path that installed the trigger, the trigger body also expects a field absent from the canonical row type.
- **If the alternate table is created first**, later lifecycle, override, and dashboard SQL expects `status`, while the alternate definition does not supply it. The migration sequence therefore has incompatible schema assumptions in either direction unless an authoritative reconciliation step exists.

The repository evidence establishes a source-level schema conflict, not the live deployed table shape or the actual historical execution order. Do not solve this by simply renaming the duplicate timestamp or adding both sets of status columns: that would create two competing state machines and could allow contradictory payment/release states.

## Dashboard active-role migration

The same review found that `20260929203000_active_dashboard_role_context.sql` derives a second function by applying literal text replacements to `pg_get_functiondef('public.get_role_dashboard_summary()')`. The required source function and exact replacement markers are present in the repository's preceding dashboard migration. The migration currently does not assert at SQL runtime that every replacement matched.

A source-level regression was added to the existing `scripts/role-dashboard-contract.mjs` test. It now pins:
- the canonical `service_orders.status` definition and lifecycle;
- the incompatible `payment_status` / `fulfillment_status` declaration and trigger dependency in the colliding migration;
- the downstream status-based dashboard and billing RPC expectations; and
- the exact dynamic active-role function replacement markers.

This regression detects source drift in CI. It does not make the historical SQL runtime-safe and does not substitute for a clean replay.

## Required resolution path

1. Recover and verify the original applied SQL and per-environment migration ledger for the duplicate group.
2. Establish the authoritative service-order table shape from a separately authorized, read-only catalog inspection or a disposable PostgreSQL replay.
3. Design one canonical state model and explicit data-preserving reconciliation for any existing rows and RPC callers.
4. Preserve old migration files; implement any correction as a separately reviewed forward migration only after the historical chain and target schema are proven.
5. Do not begin full clean replay while the 21 duplicate migration identities remain unresolved.

No historical migration SQL was edited, no migration was applied, and no Supabase branch was created.


## Additional security and privacy blockers pinned in CI

The divergent HIMS workflow migration also defines SECURITY DEFINER functions with `SET search_path = public`. This is weaker than the fixed empty search path used by the newer forward-repair conventions and requires a signature-by-signature dependency review before any replacement is designed.

Its `audit_patient_changes()` trigger writes complete `OLD` and `NEW` patient rows to JSONB. That can retain fields unrelated to the audit event and expands the exposure surface of the audit table. A replacement must use an explicit allowlist of changed, non-sensitive fields or a narrowly scoped event payload, with facility-aware read access and retention rules. Do not simply remove the audit trail or assume that current table RLS protects copied JSONB.

A new source contract, `scripts/migration-20260912162000-service-order-conflict-contract.mjs`, is part of `npm run test:migration-parity`. It pins the canonical status-based service-order model, the incompatible alternate fields and trigger/index dependencies, the downstream dashboard/hardening expectations, and these search-path and full-row audit risks. The contract is evidence only; it intentionally does not rewrite historical SQL or mark the collision resolved.

No database replay or application was performed.

## Live project catalog verification — 2026-11-27

A read-only inspection of project `ygqoptvezotdqhtimdkr` confirms the live `public.service_orders` table is status-based: it has `status` (default `pending_payment_approval`) and lifecycle timestamps/actors, but no `payment_status` or `fulfillment_status` columns. This is the current deployed shape, not proof of which colliding historical SQL was applied. The divergent HIMS migration remains a clean-replay blocker because its index and trigger assume columns absent from the live canonical table.

The live project has 417 unique migration ledger rows, and its version/name identities exactly match the repository's saved 417-entry baseline. The ledger does not contain SQL bodies or checksums, so this does not recover the missing original canonical migration or establish the colliding files' original deployment order.

The live `patient_audit` table stores `old_record` and `new_record` JSONB. Its `audit_patient_changes()` trigger function is SECURITY DEFINER with `search_path=pg_catalog, public`. The live advisor also flags `ensure_updated_at()` for mutable search_path. Treat these as privacy and function-hardening items for exact-signature forward review, not as justification for a blanket function rewrite.

Full read-only findings are recorded in `docs/engineering/live-supabase-catalog-security-audit-2026-11-27.md`.


## Application consumer reconciliation — 2026-12-01

A targeted repository code search confirmed the application workflow uses the canonical single-column lifecycle:

- `src/lib/workflow.ts` models `ServiceOrderStatus` and delegates release, in-progress, and completion to the server RPCs.
- `src/pages/AccountsApprovals.tsx` reads and filters `service_orders.status`.
- `src/pages/DepartmentQueue.tsx` consumes the `get_department_queue` projection's `service_order_status` and uses the canonical lifecycle helpers.
- The production baseline document records that the hosted service-order reconciliation intentionally did not introduce `payment_status` or `fulfillment_status`.

The search also found `src/lib/himsWorkflow.ts` contained an unused TypeScript helper state machine with `paymentStatus` and `fulfillmentStatus`. Repository-wide code search found no imports or callers of `canReleaseServiceOrder`, `applyServiceOrderPayment`, or the associated dual-state types. That dead alternate state machine has now been removed; the unrelated BMI and vital-priority helpers remain.

The service-order collision source contract now pins the UI/RPC consumers to the canonical `status` lifecycle and asserts that the unused dual-state types and fields do not reappear in application helpers. This is an application-source correction only: it does not remove or rewrite either historical SQL migration.

### Updated disposition

The application-level model conflict is now contained: current UI and workflow clients use the canonical `status` field, and the unused dual-state helper is gone. The historical clean-replay conflict remains unresolved because both `20260912162000` files still share one migration identity, and the divergent SQL has a `20260912162001` follow-up that continues to assume the alternate fields. Do not mark this collision resolved or replay-authorized until exact original source/ledger provenance and a safe treatment of the historical SQL are established.
