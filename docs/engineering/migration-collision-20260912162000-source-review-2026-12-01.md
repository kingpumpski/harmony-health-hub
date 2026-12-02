# Duplicate migration source review: 20260912162000 — HIMS workflow and clinical audit collision

## Scope and evidence

Static source review of:

- `20260912162000_hims_workflow_completion.sql`
- `20260912162000_clinical_change_audit_hardening.sql`
- `20260912162001_hims_workflow_completion.sql`
- The original baseline `20260911004959_e283cf8c-f6e8-4347-b4c0-689d591d33e4.sql`
- Canonical lifecycle migration `20260911233000_phase2_service_order_payment_gating.sql`
- Later service-order RPC hardening and reconciliation migrations
- Current application consumers `src/lib/workflow.ts`, `src/pages/AccountsApprovals.tsx`, and `src/pages/DepartmentQueue.tsx`

This is not a live database inspection. It does not establish which body was applied to the hosted Supabase project.

## Executive finding

The two files named `20260912162000_*.sql` are separate changes and must not be collapsed into one feature:

1. HIMS workflow completion creates facility/laboratory/inpatient workflow structures, patient-row audit, and a second service-order state machine.
2. Clinical change-audit hardening installs a shared trigger function that records changes to encounters, diagnoses, prescriptions, triage assessments, lab catalogue and insurance claims through `record_system_audit`.

Both scopes have legitimate downstream purpose. The timestamp collision remains a migration-identity blocker; neither source should be deleted or arbitrarily renumbered.

The HIMS workflow source also conflicts with the established service-order and legacy schema contracts. Its `20260912162001` follow-up adds compatibility columns in selected areas but does not fully reconcile the original schema.

## Service-order contract conflict

The original baseline creates `service_orders.status` with initial value `pending_payment`, together with `requested_by`, `approved_by`, `related_entity_id`, `invoice_id`, `service_name`, and `amount`.

The canonical payment-gating migration then:
- Normalizes `pending_payment` to `pending_payment_approval`.
- Defines the canonical state vocabulary: `pending_payment_approval`, `released`, `in_progress`, `completed`, `cancelled`.
- States that lifecycle writes are RPC-controlled and removes the old direct UPDATE policy.
- Implements payment release and department progression around `service_orders.status`.

The colliding HIMS migration instead creates `payment_status` and `fulfillment_status`, and its trigger validates `NEW.fulfillment_status` without validating or synchronizing `NEW.status`. The follow-up adds those two columns to an already existing `service_orders` table, but does not map them to the canonical status lifecycle.

It also creates an authenticated `FOR UPDATE` policy named `service_orders_release` that permits clinical staff, accountants and admins to update service orders directly. This reopens a direct-write policy after the canonical lifecycle migration removed the earlier direct UPDATE policy. The reviewed finalization migration revokes direct writes from several clinical tables but does not revoke UPDATE on `service_orders`. Later release/override RPCs and the application continue to use `status`.

This is not just duplicate naming: depending on which migration bodies and ACLs were applied, the effective service-order lifecycle can have two unsynchronized state representations and a direct-update path inconsistent with the RPC-only design.

## Incomplete compatibility follow-up

The follow-up `20260912162001` differs from the first HIMS source by four additive reconciliation blocks:

- Additional columns on `facility_settings`.
- `sort_order` on `lab_test_parameters`.
- Selected missing columns on `service_orders`.
- `seen_at` and `assessment` on `inpatient_reviews`.

Those patches do not fully reconcile the original baseline:

| Object | Original baseline | HIMS expectation | Follow-up gap |
|---|---|---|---|
| `facility_settings.id` | `TEXT`, default `'default'` | `UUID`, generated default | No identity type/default reconciliation |
| `lab_test_catalog` | `specimen`, `method`, `price`, `turnaround_hours`, `notes` | `specimen_type`, `description`, `interpretation_notes`, category and active catalogue shape | No ALTER TABLE reconciliation for the legacy catalogue |
| `lab_test_parameters` | `name`, `ref_low`, `ref_high`, `ref_text`, `display_order` | `code`, `value_type`, `reference_low`, `reference_high`, `reference_text`, `sort_order` | Adds only `sort_order`; required code/value/reference columns remain unaddressed |

Therefore, the follow-up must not be described as a complete compatibility migration for existing installations. A clean install and an upgrade from the original baseline can produce different effective schemas.

## Clinical audit coexistence

The clinical-change audit migration records structured events through the existing system audit function and attaches triggers to six clinical tables. The HIMS migration separately creates `patient_audit` and a patient-table trigger that stores old/new patient JSON.

These are distinct audit streams, not interchangeable implementations. Their retention, access, payload minimization, DELETE behavior and trigger installation must be evaluated independently. Preserve both intended audit scopes while preventing duplicate trigger installation or accidental replacement of existing audit functions.

## Application and downstream evidence

The current application workflow client and Accounts/Department worklists consume `service_orders.status`; the later billing release/override RPCs also test and update that column. The HIMS dual-state fields are not used by the current application workflow client.

This supports `status` as the current source-level application contract. It does not prove hosted schema or migration-ledger history.

## Required resolution

1. Recover exact hosted migration version/name/body and deployment evidence for the duplicate timestamp and the `20260912162001` follow-up.
2. Snapshot the hosted definitions for `facility_settings`, `lab_test_catalog`, `lab_test_parameters`, `service_orders`, `patient_audit`, and all related constraints, indexes, triggers, policies and grants.
3. Choose one canonical service-order state machine. Do not retain two unsynchronized status columns. Reconcile the HIMS queue semantics into the established `status` lifecycle or explicitly redesign the whole application/database contract in a separately reviewed change.
4. Restore and verify the RPC-only service-order write boundary. Test authenticated UPDATE privileges and RLS policies, not just policy names.
5. Design data-preserving compatibility for the facility and laboratory legacy shapes. Include deterministic mappings and preflight checks for invalid/ambiguous legacy values.
6. Verify both audit streams, including payload minimization, actor attribution, DELETE behavior, retention and authenticated read boundaries.
7. Test clean bootstrap and upgrade from each known deployed baseline in separate disposable PostgreSQL databases. Assert identical effective schema, RLS, ACLs, triggers and RPC behavior.

## Safety and status

- Historical migration files remain unchanged.
- No migration was executed or renumbered.
- No hosted Supabase schema, patient data or migration ledger was modified.
- Version `20260912162000` remains blocked from replay until provenance and reconciliation are complete.
- The source-level regression contract is wired into `npm run test:migration-parity`; this review does not claim that the script or pgTAP/database tests were executed.


## Forward-only clinical audit payload minimization (2026-12-02)

A follow-up review confirmed that `20260912162000_clinical_change_audit_hardening.sql` attaches a shared trigger to six clinical tables and writes complete OLD/NEW row JSON into the system audit metadata. This is a separate audit stream from the patient-specific audit tables; the existing patient-audit minimization migrations do not replace this trigger function.

Added forward-only migration `20261202100000_minimize_clinical_change_audit_payloads.sql`. It preserves the six triggers, event name, entity/table identity, actor attribution, operation and changed-field names, but no longer stores the clinical row values. It also pins an empty search_path and revokes direct execution from PUBLIC, anon and authenticated. The source regression and 8-assertion pgTAP contracts are registered.

This repair is additive and has not been applied to hosted Supabase. The historical audit payloads are not rewritten or deleted. Runtime trigger behavior, catalog ACLs and clean/upgrade replay remain unverified until the migration identity gate is resolved and disposable PostgreSQL tests run.


## Forward-only service-order write-boundary restoration (2026-12-02)

The canonical service-order payment-gating migration removes the prior broad authenticated UPDATE policy and documents lifecycle writes as RPC-controlled. The HIMS compatibility migration later adds `service_orders_release` as an authenticated UPDATE policy. This reopens direct table updates, contrary to the canonical application workflow, which uses the release, in-progress and completion RPCs.

Added forward-only migration `20261202110000_restore_service_order_rpc_only_write_boundary.sql` to remove only the reintroduced `service_orders_release` policy. It does not modify service-order rows, status values, payment data, dual-state compatibility columns or historical migrations. A source contract and four-assertion pgTAP contract verify the policy removal and continued presence of the authoritative lifecycle RPCs.



The forward repair also revokes the inherited `UPDATE` table privilege from `PUBLIC`, `anon` and `authenticated`. The original canonical baseline granted `SELECT, INSERT, UPDATE, DELETE` to `authenticated`; removing the reintroduced RLS policy alone did not remove that underlying privilege. The five-assertion pgTAP contract now checks both the absence of an authenticated UPDATE/ALL policy and `has_table_privilege('authenticated', 'public.service_orders', 'UPDATE') = false`, while confirming the authoritative lifecycle RPCs remain present.
This source-level repair has not been applied to hosted Supabase or exercised against PostgreSQL. The pgTAP contract will run only after migration identity reconciliation permits a clean database replay.


## Laboratory catalogue lineage and compatibility boundary (2026-12-02)

A further source review traced the legacy laboratory tables into the current application path:

- The original baseline defines lab_test_catalog with legacy fields such as code, name, specimen, method, price, turnaround_hours and notes.
- The colliding HIMS migration uses CREATE TABLE IF NOT EXISTS for that same legacy table but expects a different shape, and its follow-up does not add the missing catalogue columns. The legacy lab_test_parameters table is similarly only partially reconciled: the follow-up adds sort_order, but does not add the newer code, value_type and reference fields.
- The current Laboratory page instead loads get_laboratory_workspace. That facility-scoped RPC returns lab_test_catalogue, including structured parameters JSON, and current orders link through lab_test_catalogue_id. Current panel management uses get_laboratory_test_groups and catalogue-linked test IDs.
- The newer lab_test_catalogue and the older lab_test_catalog / lab_test_parameters structures are therefore distinct contracts. The inspected source does not establish a data-copy or reconciliation migration between them.

The source regression contract now pins this boundary: the active workspace and UI must continue to use the facility-scoped modern catalogue, while the legacy relational tables remain explicitly identified as unreconciled. No schema rename, merge, or data migration is introduced in this batch. Before any future consolidation, inventory legacy catalogue rows, parameter rows, lab-order foreign-key/link usage, duplicate test codes, and historical result references; then design an idempotent, lossless mapping and clean/upgrade replay tests.

This is source-level evidence only. It does not prove which schema version or catalogue rows exist in hosted Supabase, and no hosted data was modified.


## Facility-settings identity consumer mismatch (2026-12-02)

The facility-settings conflict also reaches a current application read path. The original baseline defines `facility_settings.id` as `TEXT` with the singleton key `'default'`; the HIMS migration declares the same table with a generated `UUID` primary key and the follow-up does not convert or otherwise reconcile the existing identity column. The current `src/lib/workflow.ts` payment-flow reader still queries `facility_settings.payment_flow` with `eq('id', 'default')`. This is a concrete source-level incompatibility, not proof of the hosted column type: depending on which schema lineage is deployed, the query may target a missing column or compare a UUID key with a text singleton key.

The migration collision source contract now pins this consumer/schema mismatch so a future schema-consolidation change cannot overlook it. No application query or schema was changed in this batch because the hosted schema lineage and intended facility-settings cardinality remain unverified. Resolution requires a live schema snapshot, confirmation whether settings are global-singleton or facility-scoped, and a backward-compatible read/write contract before introducing any identity migration.
