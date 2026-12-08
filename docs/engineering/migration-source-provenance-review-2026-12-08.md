# Duplicate migration source provenance and contract review — 8 December 2026

## Scope and method

Read-only GitHub source review of the two earliest duplicate-version groups in the active migration tree. The current branch is `chore/forward-only-migration-governance`, at the time of review `2e572c4fda3cd8ed1d750887d0153ef9ae05197b`.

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

## 4. Provenance interpretation

The introducing commits are distinct and chronologically ordered within each duplicate pair. That proves the files were independently committed, not that their migration execution order is known. The current migration tree's lexical ordering may cause one file to execute before the other in a fresh replay, but that does not recover the historical order or prove hosted application.

For both version groups, the Git source blobs and introducing commits are now recorded. The next required evidence is:
1. full commit ancestry for each introducing commit relative to the canonical repository history;
2. all later commits that modified each file (if any);
3. matching migration ledger identity and environment-specific application evidence;
4. hosted object-definition comparison for all objects created/altered by each candidate;
5. dependency-ordered replay in an isolated PostgreSQL 17 database.

## 5. Disposition

| Version | Candidate disposition | Why |
|---|---|---|
| `20260912003000` | Unresolved; preserve both | Distinct triage and pharmacy/imaging contracts; static risks need live-object comparison |
| `20260912010000` | Unresolved; preserve both | Distinct anaesthesia and AI provenance contracts; policy/FK/attribution risks need live-object comparison |

Do not delete, rename, merge, or renumber either file. Do not fabricate a single canonical historical migration. Keep the migration preflight fail-closed until all 21 collision groups, the missing canonical baseline source, and hosted ledger identity gaps have evidence-backed dispositions.

## Release and safety status

This is documentation-only forensic work. No hosted DDL, migration apply, ledger repair, reset, Auth/Storage configuration change, extension install, or merge was performed. Production migration deployment remains blocked pending identity recovery and successful isolated replay.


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

## 4. Provenance interpretation

