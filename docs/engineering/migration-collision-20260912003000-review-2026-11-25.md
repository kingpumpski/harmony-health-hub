# Migration collision group review — 20260912003000

**Review date:** 2026-11-25  
**Hosted project:** `ygqoptvezotdqhtimdkr`  
**Scope:** read-only source and canonical catalog comparison

## Candidates

| Candidate | Feature |
|---|---|
| `20260912003000_phase2_pharmacy_procedure_imaging_gates.sql` | Imaging order/payment gate, procedure charge column, medication/procedure payment trigger |
| `20260912003000_phase4_triage.sql` | Triage assessment persistence, indexes, RLS policies and updated-at trigger |

The two files have different SHA-256 fingerprints in the collision inventory. Neither exact version prefix appears in the captured 417-entry hosted migration ledger. That absence is not proof that the SQL was never executed under another identity or manually.

## Static overlap review

No same-named table is explicitly created by both candidates:
- Phase 2 creates `imaging_orders`, alters `procedure_notes`, and creates/replaces `create_imaging_order_with_payment_gate` and `enforce_service_payment_gate`.
- Phase 4 creates `triage_assessments`.

They do share dependencies on existing patient/auth/clinical helper objects, and Phase 2 touches `medication_administrations` via a trigger. This looks like two separate feature tracks rather than two competing versions of one feature. It is not sufficient evidence to renumber either file.

## Canonical catalog comparison

Both feature families are present in the canonical database.

### Imaging

The live `imaging_orders` table contains the candidate's core fields plus later additions including:
- `facility_id`
- `started_at`
- `completed_at`
- `acknowledged_at`
- `acknowledged_by`

The live `procedure_notes.charge_amount` column also exists.

The live `create_imaging_order_with_payment_gate` function is materially hardened beyond the original candidate:
- checks authentication and explicit clinical/administrative roles;
- verifies patient is active and validates patient facility context;
- checks optional encounter belongs to the patient, is not closed, and matches facility;
- inserts facility attribution on imaging and service orders;
- pins an empty search path.

This is evidence that later forward hardening exists in the live schema. It does not prove which historical migration file was applied.

### Triage

The live `triage_assessments` table exists with the expected core assessment fields and later `bmi` and `facility_id` columns.

There is a notable difference from the original candidate: several vital-sign fields that the candidate declared NOT NULL are nullable in the live catalog. The original candidate's check constraints and current live constraint definitions must be compared before any replay decision. Do not replay the original CREATE TABLE definition over the evolved live table and assume `IF NOT EXISTS` reconciles its nullability or checks.

## Disposition

**Provisional classification: both feature tracks appear required; no winner selected.**

The canonical schema contains both imaging and triage feature families. The imaging RPC and both table schemas have evolved since the candidate bodies. Therefore:
- preserve both source files unchanged;
- do not delete either file;
- do not renumber either file based solely on this comparison;
- recover original Git/deployment provenance and all subsequent migrations affecting these objects;
- compare full live constraints, indexes, policies, triggers, grants, function ACLs and function bodies;
- replay the two feature tracks plus later hardening on disposable PostgreSQL 17/Supabase after the baseline/bootstrap path is agreed.

This group is a useful example of why a collision must not be resolved by selecting one candidate: the files appear to represent distinct required modules, while the authoritative live schema contains later changes that neither original file fully describes.


## Forward-chain source reconciliation — 2026-12-01

The imaging and triage candidates remain separate feature tracks. Later source migrations provide cumulative hardening:

- Imaging: `20260914130000_imaging_lifecycle_server_authority.sql` moves start/completion to lifecycle RPCs; `20260914140000_clinical_direct_mutation_surface_hardening.sql` revokes direct INSERT; the lifecycle migration revokes direct UPDATE/DELETE. `20261001102129_harden_admission_and_imaging_facility_context.sql` redefines imaging creation with active-patient and encounter facility checks and persists facility attribution. `20261001104701_harden_encounter_submit_imaging_facility_context.sql` hardens completion; `20261003120000_harden_patient_emergency_imaging_facility_context.sql` hardens start and validates linked service-order facility lineage.
- Triage: `20260914170000_clinical_triage_medication_mutation_hardening.sql` closes direct table DML; `20260928220815_harden_triage_priority_authority.sql` removes the client-controlled critical flag and derives it from validated priority; `20260928224825_harden_triage_table_data_api_boundary.sql` removes PUBLIC/anon table grants; `20260929060000_triage_server_vital_requirement_parity.sql` adds a database-level measured-vital requirement; `20260929062000_triage_offline_replay_race_safety.sql` makes offline replay race-safe.
- Facility context: `20260930015000_extend_clinical_facility_attribution.sql` adds triage facility attribution and a parent-patient lineage trigger. The final online and offline triage RPC definitions in `20261004204500_harden_additional_clinical_patient_writes.sql` and `20261004224000_harden_remaining_direct_patient_write_wrappers.sql` both call `assert_patient_facility_context` and persist the returned facility ID. Both imaging lifecycle paths similarly enforce patient/order/service-order facility consistency and use an empty search_path.

## Updated disposition

The source review found no remaining reason to add another imaging/triage SQL repair. A source regression contract and a 12-assertion pgTAP catalog contract now pin the cumulative access, facility, priority, vital-measurement and offline-idempotency rules. These contracts are not PostgreSQL replay evidence until the migration identity gate clears. Preserve both same-version candidates and their ordered follow-ups; neither is a substitute for the other.
