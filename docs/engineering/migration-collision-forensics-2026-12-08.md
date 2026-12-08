# Migration collision forensics — 8 December 2026

## Scope

This is a source-level and hosted-catalog comparison of two high-impact duplicate migration-version groups on `chore/forward-only-migration-governance`.

- Repository head before this forensic note: `6f0f6d6fb29585147a950076dec579b20dcbec22`
- Hosted Supabase project: `ygqoptvezotdqhtimdkr`
- PostgreSQL: 17.6.1.166
- Hosted migration ledger: 417 entries, from `20260916002251 canonical_remote_schema` through `20261026141054 reconcile_lab_catalogue_sample_quantity_rpc`
- The active repository migration tree contains 712 SQL files after the new forward-only search-path migration.
- Duplicate timestamp preflight still reports 21 duplicate versions across 44 files.

No hosted data or schema was modified. No migration history was rewritten, marked applied, renamed, reordered, or deleted.

## 1. Baseline boundary

The live ledger begins at `20260916002251 canonical_remote_schema`. The governance branch has no active `supabase/migrations/20260916002251_canonical_remote_schema.sql` file. The original source therefore remains missing from the active migration tree.

The live migration ledger records migration identities and names, not the original SQL bodies or checksums. The current live schema is not an acceptable substitute for the historical SQL body: it contains later additions and reconciliations.

The earlier canonical-baseline recovery plan remains authoritative: recover exact historical source if possible; otherwise define a separately named, provenance-backed new-environment bootstrap. Do not fabricate a September 16 migration or place a current snapshot under its historical version.

## 2. Collision group 20260912024500 — competing inpatient and clinical schema families

Files compared:

- `20260912024500_global_hims_enterprise_operations.sql`
- `20260912024500_global_hims_inpatient_emergency_theatre_insurance.sql`

Both files are additive, but they independently declare several tables with the same names and materially different contracts.

| Shared table | First file | Second file |
|---|---|---|
| `nursing_care_plans` | Uses patient/admission references, required problem/goal, nullable interventions, status/priority and review metadata | Adds patient FK and encounter linkage; requires interventions and uses a different index/lineage contract |
| `nursing_shift_handovers` | Uses `shift_date`, `shift_name`, `outstanding_tasks`, `risks_and_alerts` | Uses `ward_id`, `shift_label`, `pending_tasks`, `safety_concerns` |
| `emergency_cases` | Uses `arrival_at`, `triage_priority`, nullable complaint and one status vocabulary | Uses `arrival_time`, `acuity`, required complaint and a different status/disposition contract |
| `theatre_cases` | Uses `scheduled_at`, `theatre`, planned/cleared lifecycle and `anaesthetic_cleared` | Uses `scheduled_start/end`, `theatre_name`, urgency and requested/approved/scheduled lifecycle |
| `transfusion_records` | Uses `component`, nullable unit identifier and planned/verified/running lifecycle | Uses `blood_product`, required unit identifier, encounter linkage and a distinct status contract |

The first file also creates `wards` and `beds`; the second creates `ward_units` and `ward_beds`, plus `insurance_claims` and `insurance_claim_events` rather than the first file's `insurance_cases` table and `update_insurance_case` RPC.

### Hosted catalog comparison

The live database currently contains both naming families: `wards`, `beds`, `ward_units`, and `ward_beds`. It also contains the shared clinical tables with columns contributed by later reconciliation work. For example, the live `emergency_cases` contains both `arrival_at` and `arrival_time`, plus `triage_priority` and `acuity`; `nursing_shift_handovers` contains both the shift-label and pending-task naming variants.

This proves the current database has accumulated a compatibility surface spanning both schema families. It does **not** prove which duplicate historical file was originally applied, in what order, or whether later migrations independently introduced the same columns. Do not infer historical source selection from the current table shape.

### Disposition

**Unresolved — high impact.** These two files cannot be treated as interchangeable duplicates. Resolution requires:
1. Git blob and branch ancestry provenance for both files;
2. a column-by-column and function-by-function semantic diff;
3. dependency analysis for all subsequent RPCs, policies, triggers, and frontend consumers;
4. exact source evidence for the canonical baseline and the live ledger;
5. a disposable replay proving the intended canonical sequence.

Do not merge their SQL bodies into a new historical migration, drop either naming family, or choose one as canonical without that evidence.

## 3. Collision group 20260912162000 — independent audit and workflow foundations

Files compared:

- `20260912162000_clinical_change_audit_hardening.sql`
- `20260912162000_hims_workflow_completion.sql`

The first defines `public.audit_clinical_record_change()`, a SECURITY DEFINER trigger function that calls `public.record_system_audit`, attaches audit triggers to selected clinical tables, and revokes direct execution from PUBLIC and authenticated.

The second defines a broader HIMS workflow foundation, including:
- facility settings and a singleton configuration index;
- laboratory test catalogue and parameter tables;
- payment-gated service orders;
- inpatient review and patient audit objects;
- service-order transition validation and audit trigger functions.

The two files are not simple duplicates: their primary object sets differ. However, their shared timestamp still prevents deterministic migration ordering, and the workflow migration has dependencies on patient, encounter, admission, role, and billing objects.

### Hosted catalog comparison

The live database contains `facility_settings`, `lab_test_catalog`, `lab_test_parameters`, and `service_orders`, among the workflow objects. The live catalog contains `audit_patient_changes()`, but did not return `audit_clinical_record_change()` or `validate_service_order_transition()` under the names defined in these source candidates. It has service-order event/encounter/facility triggers with other names.

This is evidence of subsequent reconciliation or alternate implementation, not proof that either colliding source file was selected. The canonical deployed function definitions and trigger lineage must be compared to repository history before any source disposition is recorded.

### Disposition

**Unresolved — medium/high impact.** Recover Git provenance, compare all function bodies and trigger attachment lists, map current live equivalents, and replay the chosen dependency order in a disposable database. Preserve the current authoritative audit trail and service-order transition boundary during any future reconciliation.

## 4. Immediate migration engineering actions

1. Retrieve exact Git blob IDs and commit ancestry for every file in the 21 collision groups; preserve the evidence in a machine-readable resolution manifest.
2. Compare full SQL bodies, not filenames, for shared tables, functions, types, grants, triggers, policies, and dependency edges.
3. Map all collision candidates against the canonical baseline and the 417-entry hosted ledger. Keep the missing `canonical_remote_schema` source as an independent blocker.
4. Mark each collision group `resolved`, `unresolved`, or `requires-new-bootstrap` with evidence and replay status. Unresolved groups remain hard blockers.
5. Establish an isolated PostgreSQL 17 clean-install lane using the approved bootstrap design, then run the entire database contract suite.
6. Establish a separate upgrade lane using a representative schema and verified migration ledger. Never run a clean bootstrap over an existing environment.
7. Promote no migration to production until both lanes, catalog comparison, application contracts, and security review pass for the same commit SHA.

## 5. Related forward-only security remediation

A separate, non-colliding migration was added at `20261208120000_pin_ensure_updated_at_search_path.sql`. It sets the existing `public.ensure_updated_at()` trigger helper's `search_path` to empty. The helper is SECURITY INVOKER and only assigns `NEW.updated_at = now()`; built-in functions remain available from `pg_catalog`.

The existing pgTAP contract `supabase/tests/database/ensure_updated_at_search_path_contract.sql` asserts the pinned configuration. This candidate has not been applied to the hosted database. It remains subject to the migration identity and clean-replay gates.

## Release disposition

The migration identity contract still fails on the 21 duplicate timestamp groups, so the CI job stops before Supabase starts. No clean replay or pgTAP execution has yet validated the new migration. The application Quality workflow passed on commit `6f0f6d6fb29585147a950076dec579b20dcbec22`, but this does not establish database migration safety.

Production migration deployment remains blocked. This report authorizes no hosted DDL, migration apply, migration-ledger repair, reset, merge, or data transformation.
