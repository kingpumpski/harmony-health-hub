# Duplicate migration disposition register — 2026-12-01

## Purpose

This register turns the existing collision reviews into a machine-checked decision ledger. It does **not** make the migration history replayable, select a winning historical file, or authorize edits to the active migration chain.

## Current inventory

The CI diagnostic for commit `e80bd0f649284ec1175f063335810c0a804f3dba` recorded 666 SQL migrations, 21 duplicate timestamp groups containing 44 files, and zero malformed/empty migration entries. Its artifact is `migration-identity-diagnostic-46571438599`.

## Disposition summary

| Disposition | Groups | Meaning |
|---|---:|---|
| Ordered / partial-order review | 18 | Ordering evidence exists, but the files remain preserved and are not approved for replay in the current chain |
| Ordered; ACL review required | 1 | `20260912250000`; grants and effective privilege boundaries need explicit review |
| Blocked: schema and RLS conflict | 1 | `20260912024500`; five shared clinical tables have incompatible definitions and policy sets |
| Blocked: service-order state model | 1 | `20260912162000`; competing state fields and downstream dependencies cannot be combined mechanically |

The machine-readable register is `migration-collision-disposition-2026-12-01.json`. The contract compares its version set to the actual active migration inventory, so new or removed collisions force a fresh review.

## Critical blockers

### `20260912024500`

The two candidates define different shapes for `nursing_care_plans`, `nursing_shift_handovers`, `emergency_cases`, `theatre_cases`, and `transfusion_records`. They also establish separate ward/bed and insurance table families. Their permissive policies are OR-combined by PostgreSQL; the broader role-only write policy cannot be made restrictive by adding a narrower permissive policy. Existing schema and RLS contracts pin these differences. A canonical table model, explicit data/status mappings, facility-aware role/action policy design, and disposable PostgreSQL tests are prerequisites.

### `20260912162000`

The workflow-completion candidate declares `service_orders.payment_status` and `fulfillment_status`, while the established service-order lifecycle and later consumers use `status`. The divergent candidate also adds trigger/index dependencies on its alternate fields. The other candidate hardens clinical audit capture. These are distinct changes sharing one timestamp, not interchangeable alternatives. Preserve both source bodies and resolve the service-order model in a reviewed bootstrap/forward-reconciliation design; do not add both state models to production by default.

### `20260912250000`

Ordering evidence is not sufficient to waive ACL review. Confirm exact grants, effective privileges, RPC callers, and policy interactions before treating this pair as resolved.

## Required next steps

1. Finish the exact SQL-body comparison of the hosted ledger report against every candidate source. A filename or timestamp match is not proof of body identity.
2. Complete the ACL decision for `20260912250000`.
3. Resolve the two schema/state-model blockers using the approved canonical schema and application/RPC consumer inventory.
4. Build a distinct, reviewed fresh-install bootstrap from an authoritative schema snapshot. Do not relabel a current snapshot as the missing historical September baseline.
5. Keep existing installations on a separate, forward-only path tied to their verified ledger and deployed SQL.
6. Replay each path on isolated PostgreSQL and run schema, RLS, privilege, RPC, and application contract tests before proposing any release-gate change.

## Guardrails

- Historical migration files remain immutable.
- No automatic renumbering, deletion, merging, or replay of duplicate candidates.
- The active migration identity gate must continue to reject duplicate versions.
- The disposition register is a review aid, not authorization to apply SQL.
- No hosted Supabase changes were made as part of this work.
