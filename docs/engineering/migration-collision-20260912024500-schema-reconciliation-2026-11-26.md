# Duplicate 20260912024500 HIMS schema reconciliation review — 2026-11-26

## Result

The two migrations sharing version `20260912024500` are not equivalent alternatives. They encode different HIMS data models for five identically named tables, plus separate ward/bed and insurance table families. The Git DAG establishes that `global_hims_enterprise_operations.sql` precedes `global_hims_inpatient_emergency_theatre_insurance.sql` in repository history, but does not establish whether either file was deployed or which shape exists in a database.

## Five incompatible shared tables

| Table | Enterprise candidate | Global candidate | Consequence |
|---|---|---|---|
| `nursing_care_plans` | Nullable interventions; no patient FK; required creator with RESTRICT; admission link | Required interventions; patient FK CASCADE; nullable creator with SET NULL; encounter and reviewed_at | Existing rows and creator nullability cannot be reconciled by adding columns alone; FK and delete behavior differ |
| `nursing_shift_handovers` | admission_id, shift_date, shift_name, outstanding_tasks, risks_and_alerts | ward_id, shift_label, pending_tasks, safety_concerns; patient FK CASCADE | Different clinical handover workflow and ward linkage; the repository separately stages ward_id restoration |
| `emergency_cases` | arrival_at, triage_priority, optional chief_complaint, notes; status vocabulary includes transferred/deceased | arrival_time, acuity, required chief_complaint, triage_summary, disposition_at; different status vocabulary | Time, acuity and lifecycle values need semantic mapping; some enterprise statuses have no direct global equivalent |
| `theatre_cases` | theatre, anaesthetist_id, scheduled_at nullable, anaesthetic_cleared, consent_confirmed; planned/cleared lifecycle | theatre_name, anesthetist_id, scheduled_start required, scheduled_end, urgency, pre/post-op notes; requested/approved/scheduled lifecycle | Column spelling, scheduling constraints, clinical clearance fields and status values diverge |
| `transfusion_records` | component, optional unit_identifier, status includes verified/reaction, notes | blood_product, required unit_identifier, volume_ml, reaction_observed, status includes issued/cancelled | Product taxonomy, unit identity requirement, reaction representation and lifecycle differ |

The machine-readable manifest lists all candidate-only columns and the semantic differences that require explicit decisions.

## Additional distinct table families

The enterprise file creates `wards`, `beds`, and `insurance_cases`. The global file creates `ward_units`, `ward_beds`, `insurance_claims`, and `insurance_claim_events`. These are not duplicate table names, but they represent parallel models of the same operational domains. They must not be blindly merged or dropped: application consumers, foreign keys, RPCs and RLS policies need a canonical ownership decision.

## RLS and function side effects

Both files enable RLS on their own table sets and create role-based policies. On the five shared tables, policy names differ. PostgreSQL permissive policies are OR-combined for a role/command; applying both candidates can therefore broaden access beyond either candidate's intended policy set. A schema-only merge that ignores policies is unsafe.

The enterprise candidate defines `update_insurance_case`; the global candidate defines `touch_global_hims_updated_at` and `transition_insurance_claim`. Their functions and trigger arrangements are not interchangeable. The later security-hardening migrations must be reviewed against the chosen canonical model and exact function signatures.

## What is now implemented

- Added `docs/engineering/migration-collision-20260912024500-schema-manifest-2026-11-26.json`, an explicit inventory of the five shared-table shape differences, distinct table families, and non-replay disposition.
- Added `scripts/migration-20260912024500-schema-contract.mjs` and registered it under `test:migration-parity`. It checks exact candidate column sets, pins critical FK/nullability/workflow tokens, verifies distinct table families, and fails if the manifest is changed to authorize automatic merge, drop, dual-column expansion, or replay.
- Historical migration files remain untouched.

The contract is a source inventory guard. It does not validate live catalog state, data mappings, effective RLS policies, or a PostgreSQL replay.

## Reconciliation decision

No single canonical schema can responsibly be selected from repository chronology alone. Required evidence before creating a forward repair:

1. The exact authoritative database catalog for all shared and distinct tables, constraints, indexes, triggers, policies, function signatures, owners and ACLs.
2. Per-environment migration ledger and the exact SQL/blob deployed for each duplicate version.
3. Application/UI/RPC consumer inventory for both naming families and each status vocabulary.
4. A chosen canonical model with explicit mappings for statuses, nullable values, missing columns, patient/admission/encounter links, and ward/insurance relationships.
5. A disposable PostgreSQL 17 replay and regression suite for RLS, facility boundaries, clinical workflows and RPC behavior.

The user has confirmed that current database contents are test data and data loss is acceptable for the testing project. This permits considering a clean test-database reset as a future option, but it does not identify or authorize a specific database endpoint. No database was accessed or modified in this repository-only step. No Supabase branch was created.

## Migration gate

The 21 duplicate-version groups remain unresolved. The migration identity preflight must continue to fail before database services start. Do not renumber, delete, combine, or reorder historical migrations; do not synthesize migration-ledger rows; do not weaken the gate. A disposable clean database can validate a separately authored canonical fresh-install sequence only after the sequence and target are explicitly established.


## Application consumer evidence — 2026-12-01

A targeted read-only inspection of the current application pages adds a useful consumer signal for the canonical-model decision:

- `src/pages/NursingHandover.tsx` reads through the operational workspace and creates/acknowledges handovers through `create_nursing_shift_handover` and `acknowledge_nursing_handover`. Its displayed contract uses `shift_label`, `pending_tasks`, and `safety_concerns`.
- `src/pages/EmergencyBoard.tsx` uses `get_emergency_workspace`, `create_emergency_case`, and `transition_emergency_case`; its row contract uses `arrival_time` and `acuity`, with the global candidate's emergency status vocabulary.
- `src/pages/TheatreBoard.tsx` uses the theatre RPC workflow and displays `theatre_name` and `scheduled_start`.
- `src/pages/TransfusionBoard.tsx` uses transfusion RPCs and displays `blood_product`, `unit_identifier`, and `reaction_observed`.
- `src/pages/ClinicalOperations.tsx` uses the same RPC parameter vocabulary for care plans, emergency, theatre, transfusion and insurance claim creation; notably it sends `_acuity`, `_scheduled_start`, and `_blood_product`.
- `src/pages/InsuranceClaims.tsx` uses the canonical claim lifecycle RPCs and a claim shape with `member_number`, `amount_claimed`, `amount_approved`, `amount_paid`, and statuses including `acknowledged` and `resubmission_required`.
- `src/pages/AdmissionManagement.tsx` uses secured workspace RPCs for admissions, wards and beds rather than direct table writes.

This is evidence that the **current UI/RPC contract is oriented toward the global-candidate vocabulary** for these workflows. It is not proof that the global migration file was the deployed source, that every RPC currently maps to those exact base tables, or that the enterprise-family objects are unused by other consumers. In particular, the application reads and writes through RPCs, so the RPC definitions and their underlying table references remain a required part of the inventory before any schema migration is designed.

### Updated next evidence gate

1. Trace the seven named RPCs/workspace functions above to their live/repository definitions and record each underlying table, column, lifecycle mapping and facility predicate.
2. Search all repository callers (including Edge Functions, reports, exports and background jobs) for both table families: `wards`/`beds` versus `ward_units`/`ward_beds`, and `insurance_cases` versus `insurance_claims`.
3. Compare that complete dependency graph with the authoritative catalog and per-environment ledger before selecting a canonical model.
4. Only then prepare a separately reviewed forward migration or fresh-install sequence; preserve both historical source files unchanged.

No SQL was changed, no migration was applied, and no hosted database was modified during this consumer review.


## Downstream domain-consumer distinction — 2026-12-01

A second pass over later migrations confirms that the distinct insurance tables are not simply competing versions of one entity:

- `insurance_cases` is still consumed as **patient coverage / eligibility context**. Claim-to-invoice reconciliation and claim reconciliation read-context functions use eligible cases as a fallback source for `insurance_company_id`.
- `insurance_claims` is the **claim transaction and financial lifecycle** used by the Insurance Claims worklist and invoice reconciliation RPCs. Its amount fields and lifecycle are not a replacement for patient eligibility records.
- Consequently, dropping `insurance_cases` because `insurance_claims` exists would break insurer inheritance and historical eligibility lookup. Conversely, treating every `insurance_cases` row as a submitted claim would conflate two different business records.

The ward/bed families also have distinct current and legacy dependencies:

- The admission UI uses secured workspace and admission workflow RPCs; the current inpatient bed-transfer contract explicitly targets `ward_units` and `ward_beds`.
- Later facility-attribution and unresolved-record review migrations still reference `wards` and `beds`. Those are migration-lineage and facility-reconciliation dependencies, even though the primary admission workflow uses the `ward_units` / `ward_beds` model.
- The old ward/bed tables therefore cannot be dropped as part of a simplistic duplicate-family cleanup. Their data, RPC references, and any retirement/bridge process need a separate explicit decision.

### CI protection added

The schema manifest now records exact downstream consumer files and required SQL/UI tokens for both insurance concepts and both ward/bed families. The schema source contract checks those dependencies alongside the five shared clinical table shapes and policy pairs. This is a source-level regression guard; it does not certify that every runtime object in the hosted database matches the repository.

### Updated reconciliation decision

The insurance eligibility case and insurance claim ledger should be modelled as related but separate entities, not merged. The ward/bed families need a staged compatibility/retirement analysis, not automatic deletion. The five shared clinical table collisions and their OR-combined permissive RLS policies remain unresolved. Historical files remain untouched, and clean replay remains blocked by the duplicate-version preflight.


## Effective RPC-to-storage mapping and RLS boundary — 2026-12-01

A deeper pass through the latest forward RPC definitions narrows the earlier UI-vocabulary finding: **the current UI vocabulary is not a one-to-one copy of either duplicate table definition**. The latest secured RPCs deliberately translate between UI parameters and the selected storage columns. The effective source-level mapping found in the latest repository definitions is:

| Workflow | UI/RPC input vocabulary | Latest SQL storage mapping |
|---|---|---|
| Emergency | `_acuity` values such as `resuscitation`, `less_urgent` | Maps to enterprise-style `triage_priority` values (`critical`, `moderate`, etc.); writes facility attribution |
| Theatre | `_scheduled_start`, `_theatre_name`, `_anesthetist_id` | Writes `scheduled_start`, `theatre_name`, `anesthetist_id` and `facility_id` |
| Transfusion | `_blood_product` | Writes enterprise-style `component`; also enforces consent, unit uniqueness check, and facility attribution |
| Nursing care plan | Patient/encounter/admission and clinical text inputs | Writes `facility_id`, `interventions`, and the shared care-plan columns |
| Nursing handover | `_shift_label`, `_pending_tasks`, `_safety_concerns`, `_ward_id` | Writes `facility_id` and `ward_id` after confirming the ward belongs to the patient's facility |

This is an intentionally mixed compatibility contract: the application may use the global-candidate vocabulary while the final database RPC stores selected fields using enterprise-candidate names. Therefore, selecting the global duplicate file as a wholesale canonical schema would be unsafe. The final forward RPC definitions and the actual deployed catalog must be considered together.

### Authorization findings

- The latest creation RPCs inspected call `assert_patient_facility_context(_patient_id)` and pin `search_path` to an empty path where applicable.
- The handover RPC checks that the selected `ward_units` row belongs to the patient's facility.
- The historical direct-write lockdown and reconciliation-finalization SQL revoke authenticated INSERT/UPDATE/DELETE on all five shared clinical tables. The latest source contract now pins these revocations alongside the final RPC storage mappings.
- The five pairs of earlier permissive role-based policies remain a separate concern. PostgreSQL OR-combines permissive policies, and the source review does not establish the effective live SELECT policy set, table-level SELECT grants, or the full catalog state. Server-side RPC facility checks do not, by themselves, prove that direct table reads are facility-scoped.

### New regression protection

Added `scripts/migration-20260912024500-effective-rpc-contract.mjs` and wired it into `test:migration-parity`. It checks the latest SQL function bodies for the mappings above, patient-facility context checks, fixed search paths, ward/facility consistency, transfusion consent/unit checks, and authenticated direct-write revocations.

This is a source contract only. It does not run the SQL functions, prove live grants/policies, establish the deployed table definitions, or authorize replay. The duplicate migration identity and clinical schema/RLS collision remain blocked pending exact ledger provenance, authoritative catalog evidence, and a disposable PostgreSQL replay.


### Latest operational-workspace read scope — 2026-12-01

The later migration `20261013133000_reconcile_operational_workspace_role_resolution.sql` supersedes the earlier intermediate workspace implementation reviewed above. Its final `get_operational_workspace` definition adds the patient-facility predicate to all five clinical read branches: nursing care plans, emergency cases, nursing handovers, theatre cases, and transfusion records. It resolves platform role context explicitly and permits cross-facility platform administration only when the platform administrator has no selected facility; otherwise the patient must match the active facility. The function pins an empty search path and is executable by authenticated users only.

The effective-RPC source contract now checks these five facility-scoped read branches in addition to the creation mappings and direct-write revocations. This corrects the earlier intermediate-function concern; it does not certify the live catalog or replace direct-table RLS/SELECT privilege verification. The permissive table policies still need a live effective-policy and ACL audit because a facility-scoped SECURITY DEFINER workspace does not prove that direct SELECT is equally scoped.


## Effective policy-composition analysis — 2026-12-01

A targeted comparison of the five same-table policy pairs establishes a concrete collision mechanism. Both candidate files create default-permissive `FOR ALL TO authenticated` policies. Neither candidate marks these policies `AS RESTRICTIVE`, and neither policy family includes a facility predicate. PostgreSQL combines permissive policies with OR semantics for each command.

| Shared table | Enterprise candidate `WITH CHECK` | Global candidate `WITH CHECK` | Collision consequence if both exist |
|---|---|---|---|
| `nursing_care_plans` | Clinical-role membership | `created_by = auth.uid()` or admin | The enterprise role check can admit writes that fail the global creator check |
| `nursing_shift_handovers` | Clinical-role membership | Outgoing/incoming officer identity or admin | The enterprise role check can bypass the global officer-identity condition |
| `emergency_cases` | Clinical-role membership | Assigned officer identity, admin or front desk | The enterprise role check can bypass the global assignment condition |
| `theatre_cases` | Clinical-role membership | Creator/surgeon identity or admin | The enterprise role check can bypass the global creator/surgeon condition |
| `transfusion_records` | Clinical-role membership | Administrator/witness identity or admin | The enterprise role check can bypass the global administrator/witness condition |

This is not just duplicate policy naming. It is an authorization broadening hazard. The combined `USING` predicates also OR together, so a role admitted by either policy can read rows allowed by that policy. Because neither source policy is facility-scoped, their combination cannot establish tenant isolation.

The later RPC and direct-write hardening work narrows application write paths, but it does not prove the effective live policy set or remove all direct SELECT exposure. In particular, a revoked direct DML grant is not equivalent to a facility-scoped SELECT policy. The current source-level checks must therefore not be interpreted as proof that the deployed database has the intended effective ACL/RLS state.

### Required forward-reconciliation conditions

1. Obtain an authoritative read-only catalog export of `pg_policies`, `pg_class.relrowsecurity`, `information_schema.role_table_grants`, table ACLs, and relevant function ownership/EXECUTE grants for these five tables.
2. Record all policies after every applied migration, including later `DROP POLICY`, `ALTER POLICY`, and policy recreation statements. The two collision files alone are not the complete live policy set.
3. Select one canonical row-authorization rule per operation, with an explicit active-facility predicate and explicit exceptions for platform-level roles.
4. Preserve the current RPC-only write model where intended; explicitly revoke direct client INSERT/UPDATE/DELETE and validate that SELECT access is either facility-scoped or intentionally absent.
5. Add a PostgreSQL integration test that evaluates effective policies under representative authenticated users from two facilities, including admin, practitioner, nurse, front desk and witness roles.

### Source-contract extension

The source contract now pins the default-permissive `FOR ALL` shape and verifies that the enterprise role-only `WITH CHECK` is OR-combined with the global row-ownership/assignment conditions if both candidates are present. It fails if the policy definitions silently change to restrictive policies or lose the row-level condition tokens. This remains a source contract; it does not inspect or modify a hosted database.

No historical migration was edited, no forward migration was applied, and no hosted database was changed during this analysis.


### Later ACL hardening does not resolve the SELECT-policy collision

The subsequent source history narrows direct mutation privileges, but does not remove the read-side RLS concern:

- `20260914140000_theatre_emergency_transfusion_lifecycle_hardening.sql` revokes authenticated INSERT/UPDATE/DELETE on `theatre_cases`, `emergency_cases`, and `transfusion_records`, routing mutations through lifecycle RPCs.
- `20261127103000_lock_nursing_lifecycle_table_writes.sql` revokes all direct table privileges from PUBLIC, anon and authenticated on `nursing_shift_handovers` and `nursing_care_plans`, then explicitly restores authenticated SELECT. That SELECT remains governed by the permissive role-only policies unless later policy/catalog evidence proves otherwise.
- `20260914150000_clinical_claim_nursing_direct_mutation_hardening.sql` revokes INSERT on `nursing_care_plans` and other selected clinical tables, but the later nursing lock is the stronger complete direct-DML boundary for the two nursing tables.

Therefore, the write path and read path must be assessed separately. The RPC write path has later facility-aware protections, while direct SELECT on nursing tables is still granted by the staged ACL and the original policies do not encode a facility predicate. For emergency, theatre and transfusion, the direct DML revocation is explicit, but SELECT remains granted unless an independently verified ACL says otherwise.

Before any forward SQL is proposed, complete the full call-site scan for direct reads of these five tables and compare it with a read-only live catalog export. Only then decide whether to revoke direct SELECT in favor of secured workspace RPCs, or replace the permissive role policies with facility-scoped SELECT policies. No assumption about live grants is made from the migration source alone.
