# Duplicate migration source provenance and contract review — 8 December 2026

## Scope and method

Read-only GitHub source review consolidating all 21 duplicate-version groups in the active migration tree, extended on 8 December 2026. The current branch is `chore/forward-only-migration-governance`; the source tree reviewed for this consolidation was `a8d04f7c0847ff747d49404de9a964ad3d3d9603`.

This review records the current Git blob SHA, first observed introducing commit, commit date, object footprint, and source-level contract risks. It does not establish that either candidate was applied to the hosted database. No SQL was applied and no historical migration was edited.

## 1. Version 20260912003000 — distinct triage and pharmacy/imaging migrations

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260912003000_phase2_pharmacy_procedure_imaging_gates.sql` | `878360f5cc61194a6ebb1c0ba7832580e32bc67d` | `b5a6826c235c7736df9dde50c99e229793323e9d` | 2026-09-11 23:34:27 UTC | 7,193 bytes |
| `20260912003000_phase4_triage.sql` | `e2fe4f96eedb05a179848d887ed8e0a8a5de9466` | `b751967205499cb8e23b2668655f59e56c8deeb1` | 2026-09-11 23:58:47 UTC | 2,737 bytes |

The two files introduce different primary object sets, so neither is a semantic replacement for the other.

### Phase 2 source contract

- Adds `procedure_notes.charge_amount`.
- Creates `imaging_orders`, indexes, updated-at trigger, RLS policies, and `create_imaging_order_with_payment_gate`.
- Defines `enforce_service_payment_gate()` and attaches it to procedure-note and medication-administration inserts.
- Assumes pre-existing `procedure_notes`, `service_orders`, `medication_administrations`, `pharmacy_inventory`, and helper functions.

### Phase 4 triage source contract

- Creates `triage_assessments` with vital-sign range checks, priority classification, recorder identity, and timestamps.
- Adds patient/time and priority/time indexes, RLS policies, and an updated-at trigger.
- Assumes the patient, auth-user, role-check, clinical-staff, and timestamp-trigger contracts already exist.

### Source-level review findings (candidate risks, not deployed-state assertions)

1. In the phase-2 imaging SELECT policy, `patient_id = auth.uid()` compares a patient primary key to an auth user ID. Unless the application deliberately guarantees those identifiers are identical, this is not a reliable patient-self-access predicate. Verify the patient-to-user relationship and use its actual key path in a future corrective migration.
2. The phase-2 payment-gate trigger trusts the latest non-cancelled service-order status and only checks whether it is in an allowed set. Review the authoritative service-order transition and payment evidence model to ensure a status cannot be advanced without verified payment/coverage authorization.
3. The phase-2 pharmacy gate computes a charge from `pharmacy_inventory.unit_price * quantity_dispensed`; validate unit-of-measure, lot/expiry, pricing snapshot, and reversal semantics before treating this as a financial control.
4. The triage insert policy constrains `recorded_by = auth.uid()`, which is a useful attribution check; its SELECT policy includes `patient_id = auth.uid()` only indirectly? The source policy as committed has no patient-self branch, and should be checked against the broader patient portal access model before any change.
5. Both migrations rely on `public.touch_updated_at()`, `public.is_clinical_staff()`, and `public.has_role()`; their dependency definitions and pinned search paths must be established in the canonical replay order.

These findings require contract and consumer verification. Do not change the historical files. Any confirmed correction must be a separately versioned forward migration with focused tests.

## 2. Version 20260912010000 — distinct anaesthesia and AI provenance migrations

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260912010000_phase6_anesthetic_assessment_foundation.sql` | `042fb6fd9a6c1ad899131752d58284c65168da0e` | `eab6ad4c046e47b9934e45454c2c5cf5db49853f` | 2026-09-12 00:18:13 UTC | 3,438 bytes |
| `20260912010000_phase8_ai_clinical_provenance.sql` | `7285101988ce7ab20d96baf27c9e93f9851e0a1e` | `7930a828bbaa3732b62aff14d521f0e3955ca700` | 2026-09-12 00:28:32 UTC | 7,995 bytes |

These are also different primary object sets. The anaesthesia file creates `anesthetic_assessments` and a clinician-attribution trigger. The AI file creates `ai_clinical_sessions`, `ai_clinical_events`, review/provenance policies, a session update trigger, and `record_ai_clinical_event()`.

### Source-level review findings (candidate risks, not deployed-state assertions)

1. The AI session UPDATE policy is written as:
   `(created_by = auth.uid() OR is_admin) AND reviewed_by IS NULL OR reviewed_by = auth.uid()`.
   PostgreSQL evaluates AND before OR. Therefore the final `reviewed_by = auth.uid()` branch can independently satisfy the policy predicate. This appears broader than the accompanying owner/admin intent and requires an explicit policy rewrite in a new corrective migration after replay/source provenance is settled.
2. The same UPDATE policy does not itself restrict updates to draft sessions, despite its name/comment saying owners update drafts. A server-side transition guard should define which fields and statuses can change before and after clinician review.
3. `ai_clinical_events.actor_id` is declared NOT NULL while its foreign key uses `ON DELETE SET NULL`. Deleting an auth user would conflict with the NOT NULL constraint. Choose an intentional retention/anonymization strategy in a forward correction; do not silently drop event attribution.
4. The AI event table is described as append-only and authenticated direct INSERT/UPDATE/DELETE is revoked. Confirm table grants, function ownership, function EXECUTE grants, and service-role behavior as one contract; RLS policies alone do not replace privilege checks.
5. The anaesthesia assessor trigger fills `assessed_by` when it is null, but the insert policy does not force `assessed_by = auth.uid()` when a client supplies a non-null value. Verify whether the trusted write path prevents assessor spoofing; if not, enforce it in a server-side guard.
6. The anaesthesia update policy is admin-only. Confirm whether signed/complete assessments are intended to be immutable for clinicians and how amendments/superseding assessments are represented.

The above are static source observations. Because the duplicate-version candidates are not proven to be the deployed source, they must not be treated as confirmed live vulnerabilities without comparing the hosted catalog's exact policies, trigger definitions, function bodies, and ACLs.

## 3. Version 20260912021000 — attending history RPC and global HIMS operations

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260912021000_attending_patient_history_summary.sql` | `9fe1a0179d8dbb80f521fb9e308e99ce23408f8d` | `a34225c25ad8fe59c013b187240a0d17fb152aa9` | 2026-09-12 00:56:04 UTC | 5,246 bytes |
| `20260912021000_global_hims_operations.sql` | `31023d0902e49c44e00a029265e8a55132718f4e` | `2327065dfb9a2a7b1843e4f49d5f71d47a9f10c0` | 2026-09-12 01:21:06 UTC | 8,241 bytes |

The first file defines a SECURITY DEFINER RPC, `get_attending_patient_history(UUID, UUID)`, that returns patient demographics, allergies, chronic conditions, prior encounters, diagnoses, abnormal laboratory results, prescriptions, latest observations, and active admission details. It grants execution to authenticated after revoking PUBLIC. The second creates facility configuration, system audit, maternity episode and observation tables, RLS policies, timestamp triggers, and `record_system_audit()`.

### Source-level review findings (candidate risks, not deployed-state assertions)

1. The attending-history RPC checks that the caller has one of a set of broad clinical roles, but it does not check facility membership, care-team assignment, encounter relationship, or another patient-level authorization before returning sensitive clinical history. If this is not an intentional global clinical access model, add a server-authoritative patient-access predicate before any future deployment.
2. The attending-history RPC's role check queries `user_roles` directly and compares `role::text`; verify this remains consistent with the authoritative role helper, role revocation behavior, and facility scoping.
3. The global operations migration permits authenticated users to INSERT directly into `system_audit_log` when `actor_id = auth.uid()`, while also exposing `record_system_audit()`. Confirm that direct inserts cannot bypass required event shape, severity validation, immutable attribution, or metadata controls.
4. The maternity write policies use broad clinical roles. Their WITH CHECK clauses constrain `created_by` / `recorded_by` only on writes, while the UPDATE path may permit modification of records beyond the original author. Confirm whether this is the intended shared-care model and whether facility scoping is required.
5. The `facility_configuration` read policy intentionally allows all authenticated users to read all configuration fields. Review whether future configuration additions could accidentally expose secrets or internal-only settings through this broad row policy.
6. The RPCs and trigger functions use `SET search_path = public`; their exact deployed definitions, ownership, and grants require the same SECURITY DEFINER review as the wider 279-function set.

The source-level observations are not proof of a deployed vulnerability. The hosted catalog's exact function bodies, RLS policies, grants, and application authorization paths must be compared before a corrective migration is designed.

### Disposition

**Unresolved — high impact.** The two files introduce distinct clinical-history and maternity/administrative object families. Preserve both candidates. The history RPC's patient-level authorization boundary is a priority for live-object comparison because it returns a wide set of sensitive patient data.



## 4. Version 20260912200000 — laboratory catalogue/audit and prescription payment lifecycle

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260912200000_phase5_lab_catalogue_and_audit.sql` | `7221598a48b769379a77a7af03632a1d7107a3dc` | `2d2d727e71d57004dfb559d6e8636499d18cf1b1` | 2026-09-12 00:04:39 UTC | 5,405 bytes |
| `20260912200000_prescription_payment_lifecycle_reconciliation.sql` | `0957a2449233d715b4ae29d2bfb526f05c6e3d37` | `e73d28ff227bf00cdc30753f09318973da9aae0b` | 2026-09-12 19:49:22 UTC | 3,534 bytes |

These are separate contracts: the first adds structured laboratory catalogue/result fields and patient-change audit; the second reconciles prescription status with invoice payments and pharmacy dispensing plans.

### Phase 5 laboratory and patient-audit source contract

- Creates `lab_test_catalogue`, links it to `lab_orders`, and adds structured numeric result, unit, reference-range, and abnormal-flag fields to `lab_results`.
- Creates `patient_audit_log`, its patient/time index, RLS policies, and an AFTER INSERT/UPDATE/DELETE patient trigger.
- Defines `audit_patient_changes()` as SECURITY DEFINER with `search_path = public`.
- Seeds six common laboratory catalogue entries using `ON CONFLICT DO NOTHING`.

### Prescription lifecycle source contract

- Defines SECURITY DEFINER trigger functions to synchronize prescription state after invoice payment changes and pharmacy dispensing-plan changes.
- Resolves a prescription from a pharmacy service order or the invoice item's prescription source.
- Marks prescriptions paid when summed invoice-item payments meet or exceed the invoice-item amount.
- Marks prescriptions dispensed or cancelled from dispensing-plan state.
- Includes a one-time UPDATE to reconcile already-paid prescription invoice lines.

### Source-level review findings (candidate risks, not deployed-state assertions)

1. The payment synchronizer sums every row in `invoice_item_payments` without an explicit payment-state, reversal, refund, or void filter. If the table stores reversals or non-settled payment events, a raw sum can overstate settled value. Confirm the canonical payment ledger semantics and use only verified, non-reversed amounts.
2. The trigger fires after INSERT or UPDATE OF amount, but not DELETE. A deleted payment row therefore does not recalculate prescription status. Confirm whether payment rows are immutable and whether reversals are represented as separate records; if not, the lifecycle must handle every supported mutation and refund path.
3. The synchronizer does not visibly demote a previously paid prescription if the net settled amount later falls below the invoice item amount. Refund/chargeback behavior and status transitions need an explicit state machine, not only a one-way threshold update.
4. The lab catalogue policies include a SELECT policy for active rows and an overlapping FOR ALL policy for admins. This is not necessarily incorrect, but it contributes to permissive-policy overlap and should be reviewed as a combined effective policy.
5. The patient audit table references patients with ON DELETE CASCADE. Deleting a patient deletes the audit history associated with that patient. Confirm legal retention, privacy erasure, and clinical-record retention requirements before accepting this as the authoritative audit design.
6. The audit trigger records `auth.uid()`; service-role, background, and other non-user initiated changes may have a null actor. Ensure system actor attribution is represented explicitly where required.
7. Both audit and lifecycle SECURITY DEFINER functions pin `search_path = public`. Their exact owner, ACLs, caller authorization, table grants, and deployed function bodies need function-by-function review.
8. The prescription lifecycle uses the invoice item's amount as its threshold and does not visibly validate that the invoice item belongs to the same patient, facility, currency, or prescription before changing status. Confirm these relationships and tenant boundaries are enforced by the linked schema and trusted write paths.
9. The migration's one-time reconciliation UPDATE is data-changing. It must be validated against production-like fixtures and payment semantics in an isolated replay; do not rerun it manually or apply it to hosted data as a repair shortcut.

These are static observations from the candidate SQL, not assertions that the deployed schema has these exact behaviors.

### Disposition

**Unresolved — high impact.** Preserve both files. The prescription lifecycle affects billing-to-dispensing state and must be compared with the current payment ledger, refunds/reversals, and stock dispensing transactions before any correction. The audit design must be reconciled with the current patient audit implementation and retention requirements.



## 5. Version 20260912250000 — laboratory write lockdown and HIMS reconciliation finalization

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260912250000_lab_direct_write_lockdown.sql` | `8bf5f79ed9a9dce2c73b2da99d09379d678ae476` | `cc9bd846f8275b6fc45cc85e21d3781a45592abe` | 2026-09-12 20:58:25 UTC | 926 bytes |
| `20260912250000_reconciliation_finalization.sql` | `3dabeb8774e53d292d0dc26e0c2aeffc752517d9` | `f3414fb1765ce5f201e06c407392fc5509935e7b` | 2026-09-12 21:00:30 UTC | 1,929 bytes |

The two files are overlapping security finalization steps, not competing schema definitions. The first removes authenticated direct-write privileges on laboratory orders/results and removes anon execution on selected laboratory RPCs. The second repeats the laboratory revokes and extends direct-write lockdown to emergency, theatre, transfusion, insurance, nursing, ward, medication-administration, and prescription tables, then explicitly grants authenticated SELECT on those operational tables.

### Dependency and lexical-order observations

- The preceding `20260912205000_clinical_write_compatibility.sql` grants authenticated UPDATE on `lab_orders` and INSERT/UPDATE on `lab_results` as a transitional compatibility path.
- Lexical ordering places `lab_direct_write_lockdown` before `reconciliation_finalization`; both revoke the same laboratory writes, and the second extends the table set. The repeated laboratory revokes are idempotent.
- The compatibility grant and the subsequent lockdown are a deliberate grant-then-revoke sequence in the migration source. Their actual hosted application sequence is not established by this source comparison alone.

### Source-level review findings (candidate risks, not deployed-state assertions)

1. Both migrations revoke table privileges from `authenticated`, but do not explicitly revoke from `PUBLIC`. Verify effective ACLs, including inherited PUBLIC privileges and any other granted roles, before concluding direct writes are impossible.
2. The second migration grants SELECT on a fixed list of operational tables. RLS remains essential; table-level SELECT does not itself scope rows. Confirm each table has enabled and appropriately scoped RLS, and verify the policies do not create cross-facility or cross-patient visibility.
3. The migrations revoke anon execution for selected laboratory RPCs but do not themselves establish the complete intended EXECUTE matrix for authenticated, service_role, and PUBLIC. Verify function ACLs, owner, SECURITY DEFINER behavior, and caller-side authorization separately.
4. The migration list includes prescription write lockdown here, while the preceding prescription payment lifecycle migration updates prescriptions from SECURITY DEFINER triggers. Ensure the trigger functions retain only the privileges needed for their internal state transitions without exposing direct client execution.
5. The finalization migration is broad and security-sensitive. Every table named in the revoke/grant list must be checked against the actual UI mutation path and secure RPCs; a missing replacement RPC could break legitimate workflows, while a permissive RLS policy could undermine the intended boundary.
6. These migrations do not define the underlying workflow RPC implementations. Their safety depends on the earlier and later transition functions, including facility, patient, actor, payment, and audit validation.

### Disposition

**Source ordering understood; deployed disposition remains unverified.** Preserve both files. Their overlap is intentional-looking and idempotent, but the effective permission boundary must be proven from the hosted ACLs and RLS policies and from application call sites. Do not broaden grants or restore direct client writes as a workaround.



## 6. Version 20260913180000 — appointment workflow and report-submission RBAC

| File | Blob SHA | Introducing commit(s) | Commit date | Size |
|---|---|---|---|---:|
| `20260913180000_reconcile_appointments_operational_workflow.sql` | `250f2467811412020a35e3c8c2807e2eb270befa` | `8f1199767c5ddc449bff009d59f50551d18f7600` | 2026-09-13 17:11:38 UTC | 5,838 bytes |
| `20260913180000_reports_center_submission_rbac.sql` | `f121cc90f409d99cd3ce9b5c5a0f2bc576475c73` | `c885357502bb2f2790db21978490cec91807d1dc`, followed by `95032b1281ff83497e097885320a606d9f8cb6ac` | 2026-09-13 23:03–23:09 UTC | 1,485 bytes |

The two migrations define independent workflows. The appointment migration adds appointment assignment and treatment lifecycle fields and three SECURITY DEFINER RPCs. The report migration defines a facility-scoped, role-gated bulk submission RPC.

### Appointment workflow source contract

- Adds attending officer, claim timestamp, treatment status/notes, start, and completion timestamps.
- Adds indexes for attending officer, treatment status, and patient schedule.
- `create_appointment_workflow` permits admin, practitioner, nurse, midwife, specialist nurse, and front-desk roles; it verifies patient existence and schedule presence.
- `claim_appointment` permits clinical roles and atomically claims an unassigned appointment or one already assigned to the caller.
- `update_appointment_workflow` validates the status vocabulary and allows updates for the assigned officer, admin, or front desk.
- Grants authenticated execution on all three RPCs.

### Report-submission source contract

- `mark_report_submissions_submitted(UUID[])` requires an authenticated caller with an admin or clinical role.
- It updates only pending/overdue submissions in facilities accessible to the caller.
- It stamps submitter and time and returns the number of rows updated.
- It revokes PUBLIC execution and grants authenticated execution.

### Source-level review findings (candidate risks, not deployed-state assertions)

1. Appointment creation and claiming verify role and patient/appointment existence, but do not visibly enforce active-facility membership or a patient-to-facility relationship in these RPC bodies. Later facility-scope migrations may add that boundary; compare the final deployed definitions before determining whether a correction is needed.
2. `claim_appointment` allows a qualifying clinical user to claim any unassigned appointment by ID without a facility predicate in this function. Confirm that RLS/underlying helper logic or later replacement RPCs provide the required facility boundary.
3. `update_appointment_workflow` validates status membership but does not enforce a transition graph. A caller meeting the update predicate can potentially move between terminal and non-terminal treatment states; confirm whether later transition hardening supersedes this function.
4. The update RPC accepts `_scheduled_at` without a null check, while create explicitly rejects a null scheduled time. Confirm database constraints and UI validation; enforce server-side schedule invariants in the authoritative final function.
5. The report submission RPC has a useful facility predicate and limits source statuses to pending/overdue. Review whether submission requires additional completeness checks, whether the update is audited, and whether partial success is intentionally represented only by a row count.
6. Both migrations define SECURITY DEFINER functions with `search_path = public`. Verify ownership, grants, pinned search path, facility scope, and whether later migrations replace the same signatures.
7. The appointment workflow sets `practitioner_id` only when the caller has the practitioner role, but stores `attending_officer_id` through a separate claim step. Verify that scheduling and claim semantics remain aligned with the frontend and staffing model.

### Disposition

**Unresolved — high impact, with later-hardening dependency.** Preserve both files. The appointment functions must be reviewed alongside all later appointment/facility hardening migrations to establish the final server-authoritative contract. The report-submission function should be checked against the current Reports Center workflow and facility access model.



## 7. Version 20260914140000 — clinical DML lockdown and theatre/emergency/transfusion lifecycle

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260914140000_clinical_direct_mutation_surface_hardening.sql` | `30a670d730ff7bf713e3e5ef5f3cc6f6a822a26b` | `a1c344bcffc88c298addf543ff2d7332e5f520dc` | 2026-09-14 11:35:48 UTC | 2,567 bytes |
| `20260914140000_theatre_emergency_transfusion_lifecycle_hardening.sql` | `2320f914bc08655648f422f514450b17ba7402d6` | `28da941416b6c4d3eb3f426cd455b70eebe6db51` | 2026-09-14 11:30:57 UTC | 10,534 bytes |

These migrations share a timestamp but have different responsibilities. The first removes direct authenticated mutation from several clinical tables and introduces a pharmacy inventory creation RPC. The second adds encounter links and server-side lifecycle RPCs for theatre, emergency, and transfusion records, then revokes direct table mutation and establishes authenticated RPC execution.

### Source-level contract mismatch requiring priority investigation

The earlier `20260912024500` collision contains two different theatre/transfusion table contracts. The inpatient/emergency/theatre/insurance variant defines theatre fields `scheduled_start`, `theatre_name`, `urgency`, and a status CHECK limited to `requested`, `approved`, `scheduled`, `in_progress`, `completed`, `cancelled`, and `postponed`. The later `create_theatre_case` function in this 20260914140000 migration instead inserts into `scheduled_at` and `theatre`, and places the supplied urgency value (`emergency`, `urgent`, or `elective`) into the `status` column. Against the second table contract, those column names and status values do not match and the insert would fail.

The same lifecycle migration inserts transfusion values into `component`, while the second 20260912024500 schema variant defines `blood_product`. This is another indication that the later RPC source is coupled to the alternate schema family. The live database's combined compatibility columns do not establish which exact source was applied or whether later replacements corrected these function bodies.

**This is a source-to-source incompatibility finding, not a confirmed hosted runtime failure.** The exact deployed `create_theatre_case` and `create_transfusion_record` definitions and live table constraints must be inspected before designing any correction.

### Additional source-level review findings (candidate risks, not deployed-state assertions)

1. The theatre transition RPC checks that a status is in the allowed set and prevents reopening completed/cancelled cases, but does not enforce a complete transition graph (for example, approval before scheduling or scheduling before in-progress). Confirm whether workflow policy is enforced in a later version.
2. The emergency transition RPC similarly blocks reopening selected terminal states but permits other state changes without a formal transition matrix. Confirm the emergency pathway and audit/event requirements.
3. Theatre, emergency, and transfusion RPCs check broad clinical roles but do not visibly check active-facility membership in these function bodies. Later facility-scope migrations may provide replacements; compare the final definitions.
4. The theatre and transfusion creation RPCs validate patient/encounter linkage when an encounter is supplied, but encounter linkage is optional. Confirm that the application is permitted to create unlinked episodes and that patient/facility ownership is checked.
5. The transfusion creation RPC requires consent confirmation, which is a useful gate, but creates the record with status `issued`. Confirm that compatibility testing, product issue validation, traceability, and required pre-administration checks are represented in the broader workflow.
6. The pharmacy inventory RPC checks non-negative stock, reorder level, and price but does not visibly require supplier, batch, expiry, or facility ownership. This is only an item-creation helper; it must not substitute for a stock movement ledger or lot-level receipt controls.
7. The first migration revokes authenticated direct DML and grants execution on selected workflow RPCs. Confirm that function ACLs, table ACLs (including PUBLIC), RLS, and all application mutation paths form one coherent boundary.

### Disposition

**Unresolved — critical schema-contract dependency.** Preserve both files. Resolve the theatre/transfusion column and status mismatch against the canonical table lineage and exact deployed function definitions before any attempt to replay or reconcile this lifecycle migration. Do not patch historical files or guess which duplicate schema family is authoritative.


## 8. Version 20260914150000 — admission/bed boundary and claim/nursing direct-mutation hardening

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260914150000_admission_bed_direct_mutation_reconciliation.sql` | `cd3407985dcd220ca6e940ecac6201eddb7f8ce2` | `4a536575bfa5b5a47ab18b9281d8b2a3e0e16d64` | 2026-09-14 11:42:59 UTC | 1,428 bytes |
| `20260914150000_clinical_claim_nursing_direct_mutation_hardening.sql` | `ada4b0e11fff5eb7e7aa9c4c5f98bbf195128529` | `56a74fa59972893051743a9175dd78e95c37ef35` | 2026-09-14 11:41:23 UTC | 379 bytes |

These files address separate mutation domains and are cumulative, not alternate schema definitions.

### Admission, encounter and bed boundary

- Revokes authenticated INSERT/UPDATE/DELETE on encounters, beds, ward_beds and admissions.
- Retains authenticated execution of `create_encounter_workflow(uuid, text, text)` and removes anon execution.
- Documents that admission/bed mutations remain locked until authoritative lifecycle RPCs are available.
- Later migrations introduce admission creation/discharge and bed assignment/release/transfer workflows, including row/advisory locking and facility-aware ward/bed validation.
- Later source review found a legacy `transfer_patient_ward_bed_workflow` path that did not fully align admission and patient facility on initial placement. A separate forward-only repair at `20261201150000_enforce_patient_facility_on_legacy_bed_movement.sql` adds fail-closed patient/admission/destination/source facility checks and a focused source contract.

### Claim, nursing and ward boundary

- Revokes authenticated direct DML on insurance_claims.
- Revokes authenticated INSERT on nursing_care_plans and ward_units.
- Later nursing and insurance hardening must be evaluated cumulatively; this migration does not define the full lifecycle RPC surface.

### Validation and disposition

**Preserve both files; ordered partial-order review with runtime blockers.** The source review recorded in `migration-collision-20260914150000-source-review-2026-12-01.md` identifies later admission and bed workflow dependencies and the legacy bed-transfer facility gap/forward repair. Remaining validation is to prove the final deployed RPC definitions, effective inherited table/function ACLs, RLS, facility lineage, frontend mutation callsites, and concurrent/idempotent bed transitions. Verify that no UI still attempts direct writes to the locked tables. The shared timestamp is not a basis for deleting either source, and the hosted ledger does not prove which exact source body was applied.

## 9. Version 20260914170000 — insurance-case and triage/medication mutation hardening

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260914170000_clinical_insurance_case_direct_mutation_hardening.sql` | `c86f3516fdd591d30af2c4d0704a2ae030f44c6c` | `5b2bfb48dde9e7832ebc8e3e26bb5ecf8b36bc17` | 2026-09-14 12:04:46 UTC | 475 bytes |
| `20260914170000_clinical_triage_medication_mutation_hardening.sql` | `15b29b3c675c0c5b2b95e856c03a69ea93bbdb7d` | `8d1295a8363a0ada4cbca2f12b571fc456abfa98` | 2026-09-14 12:01:34 UTC | 1,332 bytes |

These files define separate security boundaries and should both be preserved.

### Insurance-case mutation

- Revokes authenticated direct DML on insurance_cases.
- Revokes PUBLIC execution on the seven-argument `update_insurance_case` function and grants authenticated execution.
- A later insurance facility-hardening migration attempted a brittle literal declaration rewrite that did not match the multiline source declaration. The resulting function body referenced undeclared variables.
- A forward-only repair at `20261201140000_repair_insurance_case_facility_rpc_declaration.sql` uses a whitespace-aware, fail-closed rewrite, verifies the facility guard, and reasserts search_path and EXECUTE ACLs. Its source contract is wired into `test:insurance-claim-facility`.

### Triage and medication-administration mutation

- Revokes authenticated direct DML on triage_assessments and medication_administrations.
- Exposes explicit authenticated RPCs for triage recording and medication-administration scheduling, transition and reopening, while revoking PUBLIC EXECUTE on those entrypoints.
- Later triage migrations add patient-scoped history, reference validation, priority authority, table API lockdown, offline idempotency, vital-sign requirement parity and replay race safety. Medication-administration migrations reconcile inventory assumptions.

### Validation and disposition

**Preserve both files; ordered review with validation blockers.** The source review recorded in `migration-collision-20260914170000-source-review-2026-12-01.md` documents the insurance declaration-rewrite defect and its forward-only source repair. Remaining validation is to execute the relevant Node contracts and prove the final deployed insurance function definition, role/amount/status transition rules, facility denial/allow cases, and ACLs. For triage, validate the final RPC signatures and frontend callers, server-side vital checks, priority authority, patient/facility scope, and offline idempotency under concurrent retries. For medication administration, validate patient/facility/prescription scope, medication safety invariants and audit history. Clean-bootstrap and existing-install upgrade replay remain unproven.

## 10. Version 20260915170000 — internal function ACL boundary and insurance-index cleanup

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260915170000_reassert_internal_security_definer_execute_hardening.sql` | `a123905d76f19bb7451c329359ffad55df8a8e1e` | `871d18de198bbda2cb3c0b9605decc0fa7026322` | 2026-09-15 15:50:00 UTC | 918 bytes |
| `20260915170000_remove_duplicate_insurance_claim_indexes.sql` | `e7d8aa77049b93d85ed02071f57b60ac1034e40a` | `77f22a7639acef50e7a4dbabe8afa2e70b2c5e8e` | 2026-09-15 15:51:31 UTC | 430 bytes |

The files have separate responsibilities: one closes direct client execution on internal SECURITY DEFINER routines; the other drops two indexes claimed to be duplicates.

### Internal SECURITY DEFINER execution boundary

The migration revokes EXECUTE from PUBLIC, anon and authenticated on `audit_patient_change()`, `notify_due_medications()` and `lock_overdue_medication_slots()`. It deliberately preserves the authenticated application RPC grants. Trigger invocation does not require clients to hold direct EXECUTE on trigger functions, but the final function ownership, trigger attachment, and all caller paths still need verification.

### Insurance index cleanup

The migration drops `insurance_claims_invoice_id_idx` and `insurance_claims_patient_id_idx`, while comments claim canonical `idx_*` equivalents remain. The source review did not establish exact equivalence or constraint dependencies.

**Disposition: preserve both; do not replay the index-drop migration from comments alone.** Before any forward index cleanup, compare actual `pg_indexes` definitions and `pg_constraint` dependencies, including key order, uniqueness, predicate, expressions, included columns and operator classes. Also inspect the effective ACLs for the three internal functions and ensure trigger/scheduler invocation still works. The detailed collision review is `migration-collision-20260915170000-and-20260925200000-review-2026-12-01.md`.

## 11. Version 20260925200000 — notification advisor policies and inbound-email storage

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260925200000_notification_advisor_finalization.sql` | `f4cd0d974958d6f97a5d46a943a23f420a5839a1` | `b7ea7773e6bbc22a7d8582edbddaf15cc7eedada` | 2026-09-25 16:30:43 UTC | 4,289 bytes |
| `20260925200000_notification_inbound_email_store.sql` | `09e24398c95b438ef61412d072a8004fb8f8380b` | `e06e94d97046a9e2759c113d8a63de1c9a8864da` | 2026-09-25 20:52:57 UTC | 1,246 bytes |

These migrations form related but distinct notification contracts and should both be preserved.

### Notification advisor finalization

- Replaces `prevent_notification_audit_mutation()` with a SECURITY DEFINER definition using `search_path = public, pg_temp`.
- Replaces facility-scoped SELECT and admin mutation policies on `facility_notification_config` and `facility_notification_provider_connections`.
- Requires authenticated active-facility access, with Admin/IT Admin restrictions for mutations and provider-connection reads.
- Review the final deployed function owner/search_path and effective RLS policy set together; permissive policy composition can broaden access beyond any one policy's text.

### Inbound-email storage and webhook behavior

- Creates `notification_inbound_emails`, a provider-message idempotency index and facility/created-time index.
- Enables RLS and revokes all table privileges from anon/authenticated; the Edge Function's service-role client is the intended persistence path.
- The related application repair changes webhook retry handling: duplicate events are only acknowledged early when already processed; unprocessed events resume side effects; inbound-email persistence and delivery-status failures are returned; and the event is marked processed only after side effects succeed.
- The source review identified that inbound-email rows do not receive `facility_id`. That is acceptable only while the inbox remains inaccessible to browser roles and no facility-specific inbox behavior assumes attribution. A future facility workflow needs trusted routing and validation.

**Disposition: preserve both; validate webhook retry semantics and keep the inbox private.** Execute `notification-phase10-behavior-contract.mjs`, exercise signed provider duplicate/retry cases in an isolated environment, verify the deployed service-role Edge Function/configuration, inspect effective grants/RLS, and run clean/upgrade replay. Do not expose inbound-email rows to browser roles as a workaround. The detailed review is `migration-collision-20260915170000-and-20260925200000-review-2026-12-01.md`.

## 12. Version 20260929100000 — ward Data API boundary and insurer master data

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260929100000_harden_ward_table_data_api_boundary.sql` | `fd47dfb5473b2003aa6d6e95ef8b0b4bd585bb51` | `3c41c79111c5cec8052748c2d2f1605730e8dd35` | 2026-09-29 06:28:28 UTC | 911 bytes |
| `20260929100000_insurance_company_master_data.sql` | `f9309bf4cac93e7c9814373c11cff2cdb140c5bc` | `8b5f38a426ec8506c6509ed3211e69b8a00cb93b` | 2026-09-29 06:37:47 UTC | 6,983 bytes |

The files operate on separate object sets and should both be preserved.

### Ward table Data API boundary

The migration revokes all anon/PUBLIC privileges and authenticated direct mutation privileges on `ward_units`, `ward_beds` and `wards`. It does not change table definitions, RLS policies or workflow RPCs. The intended mutation path is server-side ward/bed lifecycle RPCs.

### Insurance-company master data

The migration creates an RLS-enabled `insurance_companies` directory, adds nullable canonical company references to patients, insurance_cases, insurance_claims and insurance_service_tariffs, and exposes list/create/update functions through explicit authenticated EXECUTE grants with PUBLIC/anon revoked. Creation/update are SECURITY DEFINER and role-gated to admin/IT-admin; the read policy is likewise admin/IT-admin only.

No same-object DDL collision or ordering dependency was found between these files. This remains a source-level partial-order finding, not proof of hosted application order. Validate final company RPC ownership/search_path/ACLs, RLS, linked-record consistency and the final facility-aware patient insurer linkage.

## 13. Version 20260929103000 — operational workspace search_path and service-catalogue department control

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260929103000_harden_operational_workspace_search_path.sql` | `b7deac76cd2f42cc04647e114faa6d1df9a9e7fd` | `3ca89e688cf272f8fe00e6ca55e13f3b7ae0f36b` | 2026-09-29 06:30:43 UTC | 301 bytes |
| `20260929103000_service_catalogue_department_control.sql` | `4c13481cb47c6d9732882b035a8d1f6414e1eafb` | `9253cdd870e3086fb86ff35af141c6cf1c2ddef0` | 2026-09-29 06:33:21 UTC | 2,954 bytes |

The files are independent and should both be preserved.

- The search-path migration pins `get_operational_workspace(text, integer)` to `pg_catalog, public` without replacing its body or changing its ACL.
- The service-catalogue migration replaces `update_service_catalogue_item`, requires the service-catalogue create permission for non-admin actors, and constrains departmental users to modifying services whose existing and target department both match their profile department. It revokes PUBLIC/anon EXECUTE and grants authenticated EXECUTE.

No same-object conflict was found. Verify the final deployed workspace function body and its facility/role filters, the service-catalogue permission helper and actor-department source, and all effective function ACLs. The existing source collision contract is a static guard only; it does not establish deployed behavior or replay success.

## 14. Version 20260929150000 — canteen, operational workspace and canonical insurer linkage

| File | Blob SHA | Introducing commit | Commit date | Size |
|---|---|---|---|---:|
| `20260929150000_canteen_dietary_operational_workspace.sql` | `2d252c80e114bc352335cd520ccabb790654d9e8` | `72b574de73d1f04fc547a458464d306dfad1581e` | 2026-09-29 09:55:21 UTC | 10,067 bytes |
| `20260929150000_operational_workspace_scope_hardening.sql` | `7ec32659efa6c1fe56d8e96f66c5783ab07a6235` | `87e44de3bff71787cd670e51a35abbf9692335f2` | 2026-09-29 14:47:56 UTC | 17,672 bytes |
| `20260929150000_patient_canonical_insurer_linkage.sql` | `388a17649cdca14aed198d6e402c85a388987418` | `6da424244894149aaf17fd944594fdfce2527c8a` | 2026-09-29 08:10:22 UTC | 2,114 bytes |

These three files define distinct object families and must all be preserved. Their shared version remains unresolved as a historical migration identity.

### Canteen dietary workspace

The migration creates meal menus/items, menu-save and active-patient-order read paths, realtime refresh and a private broadcast policy. Later changes address realtime topic authorization, reduce free-text meal-note exposure, and add facility scoping. A forward-only correction at `20261201130000_minimize_canteen_patient_order_context.sql` narrows the canteen reader to meal-service identity and dietary-plan restrictions, validates patient/order/plan facility lineage, and removes diagnoses, chronic conditions and free-text notes. This is important data minimization: canteen staff need actionable dietary restrictions, not broad clinical history.

The menu schema is centrally shared in the original source (date/meal-period uniqueness without facility_id). Do not convert it to branch-specific menus without confirming the intended operating model and updating writes, portal reads, RLS, realtime and uniqueness together.

### Operational workspace scope hardening

The source replaces multiple SECURITY DEFINER workspace readers for clinical and operational domains. Its first implementation has uneven facility scoping across branches. Later chronological corrections include role-resolution and facility filters, exact-count source replacements for appointments/patient-linked/ward/bed/AI-session predicates, and additional maternity/AI facility scoping. A remaining high-priority validation is to prove the final deployed definitions and all branches against the selected facility, including null/missing facility behavior and the explicit `system_superuser` cross-facility exception. The source-only replacement checks do not prove runtime tenant isolation.

### Canonical patient-insurer linkage

The migration defines `set_patient_insurance_company(uuid, uuid)`, locks the patient row, requires an active canonical insurer, updates the canonical insurer FK and legacy provider display field, and records an audit event. The initial function checks role but does not visibly enforce patient facility context. A later migration adds `assert_patient_facility_context` and an empty search_path; its dynamic `pg_get_functiondef` replacement must be verified against the exact function definition because the source does not fail closed when its replacement anchor is absent.

### Forward-only canteen correction and validation status

The canteen data-minimization repair has a source contract and pgTAP contract wired into the repository, with the pgTAP run deferred until an explicitly confirmed apply. The operational workspace and insurer-linkage repairs also have source-level guards. Execute the Node contracts, run pgTAP in isolated PostgreSQL, verify final RPC bodies/ACLs/RLS and facility-denial cases, and complete clean-bootstrap plus upgrade replay before merge. No hosted database changes are authorized by this source review.

**Disposition: preserve all three; ordered partial-order review with runtime validation blockers.** See `migration-collision-20260929150000-source-review-2026-12-01.md`.

## 15. Version 20260912024500 — incompatible clinical schema families

| File | Blob SHA |
|---|---|
| `20260912024500_global_hims_enterprise_operations.sql` | `9c941341bfe686985e225e5edc2fc4ad2fa132f0` |
| `20260912024500_global_hims_inpatient_emergency_theatre_insurance.sql` | `9daefaa428cd0051001ecb5a485e083c5e219444` |

Both sources use `CREATE TABLE IF NOT EXISTS` for five shared clinical table names but define incompatible columns, nullability, foreign keys and state vocabularies. They also create separate ward/bed and insurance models. PostgreSQL does not merge the second table definition into an already-created table. The resulting schema depends on which source ran first, and later application code uses the inpatient vocabulary (`ward_units`, `ward_beds`, `acuity`, `scheduled_start`, `blood_product`, `insurance_claims`). This is a **critical schema/replay blocker**, not a filename-only collision.

**Disposition: preserve both; do not replay until original deployment provenance and canonical schema are established.** Any forward reconciliation must include data-preserving column/constraint mapping, policy/trigger/ACL comparison and clean plus upgrade replay. Detailed evidence: `migration-collision-20260912024500-schema-source-review-2026-12-01.md`, `migration-collision-20260912024500-schema-reconciliation-2026-11-26.md`.

## 16. Version 20260912162000 — clinical audit and incompatible HIMS workflow completion

| File | Blob SHA |
|---|---|
| `20260912162000_clinical_change_audit_hardening.sql` | `4ae6b7310243ac28df51ba64069de3922186fd9f` |
| `20260912162000_hims_workflow_completion.sql` | `d63e633546ce322afa0b0c9c5c4d462e694e8220` |

The sources provide separate valid scopes: a shared clinical-change audit trigger and HIMS workflow structures. The HIMS source also introduces a second `service_orders` state representation (`payment_status` / `fulfillment_status`) beside the canonical `status` lifecycle, and reopens authenticated direct UPDATE through a `service_orders_release` policy after the canonical payment-gating migration established RPC-controlled transitions. Its follow-up compatibility file does not fully reconcile legacy facility-settings and laboratory catalogue shapes.

Forward-only repairs already staged in the branch minimize future clinical audit payloads and restore the service-order RPC-only write boundary, including removal of inherited authenticated UPDATE privilege. They do not rewrite historical audit rows or prove hosted deployment state.

**Disposition: preserve both; critical replay blocker until service-order state, legacy lab/facility schema and both audit streams are reconciled.** Run the source contracts and pgTAP only after disposable clean/upgrade replay becomes possible. Detailed evidence: `migration-collision-20260912162000-source-review-2026-12-01.md` and `migration-collision-service-order-schema-review-2026-11-26.md`.

## 17. Version 20260929200000 — canteen RBAC, dashboard KPI and default function ACLs

| File | Blob SHA |
|---|---|
| `20260929200000_fix_canteen_menu_rbac_realtime.sql` | `b5bdd12f31b00cce04ae3f0f2983af7b9960eb48` |
| `20260929200000_role_dashboard_kpi_cleanup.sql` | `5452cd628a1e4e06a6db53c94a01d9bfdfb6384a` |
| `20260929200000_secure_default_function_execute_privileges.sql` | `72a73298c03a49de2b588bf085a28f47429b9936` |

The files target distinct concerns: canteen menu/realtime role policies, a SECURITY INVOKER role dashboard, and prospective default EXECUTE ACLs for functions created by postgres/supabase_admin. The canteen and dashboard changes have evolved in the hosted schema. The live default ACL inspection documented in the earlier collision review found that the proposed restrictive defaults were not reflected for either owner role; the migration affects future functions only and does not retroactively secure existing RPCs.

**Disposition: preserve all three; validate the current dashboard/RLS contract and default ACLs by owner role before any prospective correction.** Do not replace the evolved live dashboard with the older candidate or assume this file retroactively fixes 313 existing SECURITY DEFINER routines. Detailed evidence: `migration-collision-20260929200000-source-review-2026-12-01.md` and `migration-collision-dashboard-default-acl-source-review-2026-11-26.md`.

## 18. Version 20260929203000 — active dashboard role context and workspace search-path batch

| File | Blob SHA |
|---|---|
| `20260929203000_active_dashboard_role_context.sql` | `bb346ad546c2c166b99e795f539d975e6eb46e26` |
| `20260929203000_harden_security_definer_read_workspace_paths_batch6.sql` | `2f2041dac2858839031df9e8a82f30a79679aa39` |

The active-role migration derives `get_role_dashboard_summary_for_role(text)` from the earlier dashboard function using literal `pg_get_functiondef` substitutions and requires the requested role to be assigned to the caller. The other migration changes search_path on a fixed batch of 14 workspace readers; it does not replace the dashboard RPC. Git ancestry orders the dashboard role-context change before the 14-function search-path batch. A later forward migration checks the active-role function's identity, SECURITY INVOKER property, role-membership predicate, search_path and ACL before hardening it.

**Disposition: preserve both; partial order is evidenced but hosted application/replay is not.** The literal replacement markers and all 14 signatures must remain guarded; final dashboard source-table RLS and active-facility behavior need disposable database validation. Detailed evidence: `migration-collision-20260929203000-review-2026-12-02.md`.

## 19. Version 20260930012000 — department queue facility boundary and high-risk RPC ACLs

| File | Blob SHA |
|---|---|
| `20260930012000_harden_department_queue_multirole.sql` | `5ae3b8ba5c04cb7e610261ce324248a19082f8c8` |
| `20260930012000_harden_high_risk_rpc_execution_boundaries.sql` | `0b87c17ded9b603daf8751ba3a25852188499ba1` |

The sources change separate RPC sets. The department-queue SECURITY DEFINER reader returns patient-identifying information but its original predicate lacks active-facility consistency. A later forward-only facility repair exists; however, the historical queue/order facility attribution was incomplete, so safe data attribution and quarantine are required before the strict reader can safely expose legacy rows. The second source is stale against the inspected canonical function catalog: it references a six-argument lab-order RPC where the live function has seven arguments and would weaken several already-empty search_path settings.

**Disposition: preserve both; neither historical candidate is approved for replay unchanged.** Finish queue lineage reconciliation and two-facility tests; retain current high-risk RPC signatures and empty search_path. Detailed evidence: `migration-collision-20260930012000-source-review-2026-12-01.md`.

## 20. Version 20261002130000 — pharmacy global catalogue/stock and appointment facility workflows

| File | Blob SHA |
|---|---|
| `20261002130000_pharmacy_global_catalogue_facility_stock_and_safety.sql` | `3a1079bea14f5e4f23e42676b3b11a07318143cf` |
| `20261002130000_scope_appointment_workflows_to_active_facility.sql` | `65d46ab1db919b3f87544ea3a3b267ad59ab6909` |

The pharmacy and appointment files address different object families. The appointment readers and creation RPCs are represented in the inspected live catalog with active-facility checks and both appointment/patient lineage. The pharmacy model correctly separates global non-patient catalogue visibility from facility-owned stock, but the original workspace function contained a facility-admin bypass for patient, prescription and dispensing-plan reads. A later forward-only repair narrows those reads to active facility, while retaining the platform-wide exception as a separate authorization path.

**Disposition: preserve both; verify the final pharmacy workspace body, facility lineage, unassigned stock controls and appointment overloads in disposable PostgreSQL.** Do not replay the original pharmacy workspace definition as the final tenant boundary. Detailed evidence: `migration-collision-20261002130000-source-review-2026-12-01.md`.

## 21. Version 20261002132500 — Patient Hub GET volatility and pharmacy category edit

| File | Blob SHA |
|---|---|
| `20261002132500_patient_hub_read_rpc_get_compatibility.sql` | `98475fe2b86f64173af74665d1d4fa85e0f45634` |
| `20261002132500_pharmacy_global_category_edit.sql` | `fb4f9ab98ae93c2468fa01265414ea2d8b384983` |

The Patient Hub migration marks six read RPCs STABLE for PostgREST GET compatibility; this does not itself grant authorization. Later replacements must retain intended volatility, SECURITY DEFINER status, empty search_path and effective ACLs, and must enforce patient/facility scope. The pharmacy category migration adds the global catalogue category update and current inventory update RPC, plus audited legacy-stock assignment. It removes older overloads and overlaps RPC definitions with the preceding pharmacy catalogue migration. The two pharmacy migrations were touched by a shared Git commit, so Git ancestry does not establish their order; source dependencies show that the catalogue migration adds columns consumed by the category-edit migration, and their duplicated function definitions are currently equivalent.

**Disposition: preserve both; keep the catalogue-before-category source dependency explicitly guarded and validate removed overloads against each environment's actual catalog.** Test PostgREST GET/POST behavior, final RPC volatility/ACL/search_path, concurrent stock updates, facility isolation and legacy assignment authorization. Detailed evidence: `migration-collision-20261002132500-source-review-2026-12-01.md` and `migration-collision-pharmacy-global-catalogue-category-edit-2026-11-27.md`.

## 22. Provenance interpretation

Git ancestry provides ordering evidence for some groups, a partial order for others, and no order where the sources share an introducing commit or are divergent. Even a proven Git commit order does not establish migration execution order in a deployed environment. Lexical filename order in a fresh migration replay is not historical deployment evidence.

For every group, retain exact source blob identities and distinguish source dependency from hosted application proof. Remaining evidence gates are:
1. full commit ancestry and subsequent modifications for every candidate;
2. exact hosted ledger version/name/body correlation and independent environment-specific deployment evidence;
3. hosted object-definition comparison for every affected table, function, trigger, policy, index and effective ACL;
4. explicit canonical schema and data-preserving compatibility decisions for incompatible contracts;
5. dependency-ordered clean-bootstrap and existing-install upgrade replay in isolated PostgreSQL 17/Supabase environments.

## 23. Disposition

| Version | Candidate disposition | Why |
|---|---|---|
| `20260912003000` | Preserve both; unresolved | Distinct triage and pharmacy/imaging contracts; policy and payment-gate risks need runtime validation |
| `20260912010000` | Preserve both; unresolved | Distinct anaesthesia and AI provenance contracts; policy/FK/attribution risks need runtime validation |
| `20260912021000` | Preserve both; unresolved | Attending-history SECURITY DEFINER scope and global HIMS facility/audit policies require catalog and caller review |
| `20260912024500` | Preserve both; critical schema blocker | Incompatible shared clinical table shapes and parallel ward/insurance models; order determines effective schema |
| `20260912162000` | Preserve both; critical schema/lifecycle blocker | Competing service-order state representations, reopened direct UPDATE, partial legacy schema compatibility |
| `20260912200000` | Preserve both; unresolved | Lab catalogue/audit and prescription payment lifecycle overlap requires effective trigger/ACL/payment-state review |
| `20260912250000` | Preserve both; unresolved | Lab direct-write lockdown and reconciliation finalization require effective ACL and RPC path validation |
| `20260913180000` | Preserve both; unresolved | Appointment workflow and Reports Center submission scopes need facility/transition verification |
| `20260914140000` | Preserve both; critical source-contract mismatch | Theatre/transfusion RPC column and state values conflict with the alternate inpatient schema contract |

| `20260914150000` | Ordered partial-order review; preserve both | Separate admission/bed and claim/nursing DML boundaries; later facility-aware RPCs and forward repair require runtime validation |
| `20260914170000` | Ordered review with validation blockers; preserve both | Separate insurance and triage/medication boundaries; later insurance declaration repair and clinical RPC validation remain pending |
| `20260915170000` | Preserve both; index-drop replay not approved | Internal function ACL hardening plus unproven duplicate-index equivalence/constraint dependencies |
| `20260925200000` | Preserve both; isolated webhook validation pending | Notification facility policies and private inbound-email persistence; webhook retry behavior needs isolated verification |
| `20260929100000` | Preserve both; partial-order review | Ward table API lockdown and separate insurer master-data/RPC contract |
| `20260929103000` | Preserve both; partial-order review | Search-path hardening and separate department-scoped service catalogue update |
| `20260929150000` | Preserve all three; runtime validation pending | Canteen workspace, broad operational readers and canonical patient-insurer linkage; facility/data-minimization repairs need replay/runtime proof |
| `20260929200000` | Preserve all three; unresolved | Canteen/menu RBAC, evolved role dashboard, prospective default function ACLs; live default ACLs did not reflect candidate |
| `20260929203000` | Preserve both; partial order evidenced | Active-role dashboard derives from earlier dashboard function; 14-function search-path batch is separate |
| `20260930012000` | Preserve both; neither replay candidate unchanged | Department queue facility gap and stale high-risk RPC signature/search_path statements |
| `20261002130000` | Preserve both; forward repair required | Pharmacy workspace admin bypass requires facility-scoped correction; appointment facility workflows represented live |
| `20261002132500` | Preserve both; dependency-ordered review | Patient Hub STABLE GET compatibility and pharmacy category edit; validate overload removals and shared-commit dependency |

Do not delete, rename, merge, or renumber either file. Do not fabricate a single canonical historical migration. Keep the migration preflight fail-closed until all 21 collision groups, the missing canonical baseline source, and hosted ledger identity gaps have evidence-backed dispositions.

## 24. Release and safety status

This is documentation-only forensic work. No hosted DDL, migration apply, ledger repair, reset, Auth/Storage configuration change, extension install, or merge was performed. Production migration deployment remains blocked pending identity recovery and successful isolated replay.

