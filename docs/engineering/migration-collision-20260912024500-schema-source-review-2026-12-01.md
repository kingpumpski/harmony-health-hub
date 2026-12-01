# Duplicate migration source review: 20260912024500 — clinical schema collision

## Scope

Compared both historical files byte-for-byte at the source level and traced the downstream canonical table/column vocabulary used by later migrations:

- `20260912024500_global_hims_enterprise_operations.sql`
- `20260912024500_global_hims_inpatient_emergency_theatre_insurance.sql`

The review is static. It does not inspect a live PostgreSQL catalog or establish which source was deployed to the hosted project.

## Executive finding

These files are not interchangeable additions. Both use `CREATE TABLE IF NOT EXISTS` for five shared public table names, but define materially incompatible columns, nullability, foreign keys, and lifecycle vocabularies. PostgreSQL will not reconcile the second definition with the first: it silently leaves the already-created relation unchanged. Consequently, the migration order determines the effective schema and can make later migrations or application code fail at runtime.

**Disposition remains blocked. Do not rename, delete, merge, or automatically renumber either file. Do not authorize replay until the historical deployment provenance and canonical schema contract are established.**

## Shared table differences

| Table | Enterprise operations source | Inpatient/emergency/theatre/insurance source |
|---|---|---|
| `nursing_care_plans` | `patient_id UUID NOT NULL` without patient FK; no `encounter_id`; nullable `interventions`; `created_by UUID NOT NULL ... ON DELETE RESTRICT`; no `reviewed_at` | Patient FK with `ON DELETE CASCADE`; `encounter_id`; `interventions TEXT NOT NULL`; nullable `created_by ... ON DELETE SET NULL`; `reviewed_at` |
| `nursing_shift_handovers` | `shift_date`, `shift_name`, `outstanding_tasks`, `risks_and_alerts`; no `ward_id` | `ward_id`, `shift_label`, `pending_tasks`, `safety_concerns`; patient FK with cascade |
| `emergency_cases` | `arrival_at`, `triage_priority`, `status` includes `deceased`; nullable patient without FK | `arrival_time`, `acuity`, `triage_summary`, `disposition_at`; status includes `referred`, `left_without_being_seen`, `cancelled`; patient FK with SET NULL |
| `theatre_cases` | `theatre`, `scheduled_at`, nullable scheduled time; `anaesthetic_cleared`, `consent_confirmed`; status includes `planned`, `cleared` | `theatre_name`, required `scheduled_start`, `scheduled_end`, `urgency`, pre/post-op notes; status includes `requested`, `approved`, `scheduled` |
| `transfusion_records` | `component`, `unit_identifier` nullable, `notes`; no patient FK | `blood_product`, `unit_identifier NOT NULL`, `volume_ml`, `reaction_observed`, patient FK with cascade, partial unique index for active unit |

The two sources also create different ward and bed models:

- Enterprise source creates `wards` and `beds`.
- Inpatient source creates `ward_units` and `ward_beds`.

They also create different insurance models:

- Enterprise source creates `insurance_cases` with eligibility and claim status fields.
- Inpatient source creates `insurance_claims` and `insurance_claim_events` with a distinct claim lifecycle.

These are not alternate spellings of one compatible schema. They represent separate models and require an explicit migration/compatibility plan if both are intended to coexist.

## Downstream evidence for the canonical application contract

Later migrations and current application query vocabulary use the inpatient source's schema:

- `20260924142000_harden_inpatient_bidirectional_link_integrity.sql` works with `ward_beds`, `admissions`, and `ward_units`.
- `20260930016000_extend_specialty_nursing_pharmacy_ai_facility_attribution.sql` adds facility lineage to `nursing_care_plans`, `nursing_shift_handovers`, `emergency_cases`, `theatre_cases`, and `transfusion_records`.
- `20261013133000_reconcile_operational_workspace_role_resolution.sql` selects `ward_units`, `ward_beds`, `emergency_cases.acuity`, `theatre_cases.scheduled_start`, `theatre_cases.theatre_name`, `transfusion_records.blood_product`, and `nursing_shift_handovers.shift_label`.
- The later operational workspace RPC uses `insurance_claims`, not `insurance_cases`.

This supports the inpatient schema as the **current source-level application contract**. It does not prove which migration body was historically applied to the hosted database or whether the other model was used by a deployed environment at some point.

## Order-dependent failure modes

1. If the enterprise source creates the shared tables first, the inpatient source's `CREATE TABLE IF NOT EXISTS` statements do not add its required columns or constraints. Later code that selects `acuity`, `scheduled_start`, `blood_product`, `shift_label`, or `ward_beds` may fail.
2. If the inpatient source creates the shared tables first, the enterprise source's shared-table DDL is skipped, so enterprise-only fields are not added. Its independent `wards`, `beds`, and `insurance_cases` tables may still be created, creating parallel operational models rather than reconciling the shared tables.
3. The two RLS policy sets are not equivalent. The enterprise source's policies and RPCs add another authorization surface, while the inpatient source has different ownership checks and status workflows. A table being present does not mean its intended policy set was installed.
4. Both sources create triggers and helper functions with different names/coverage. A replay order cannot be inferred solely from the shared table names.

## Safe resolution sequence

1. Recover the exact hosted migration version/name/body evidence for this timestamp and any related deployment logs or schema snapshots.
2. Establish the canonical schema from the deployed environment and the current application consumers, including all constraints, indexes, triggers, policies, grants and RPC signatures.
3. Build an explicit compatibility matrix for each table and determine whether enterprise-only models are required or are abandoned historical alternatives.
4. Prepare a separately reviewed forward-only migration that reconciles the deployed schema to the canonical contract. Include orphan, duplicate, invalid-state, and data-preservation preflights; do not use `CREATE TABLE IF NOT EXISTS` as a substitute for column/constraint reconciliation.
5. Validate clean bootstrap and upgrade from each known deployed baseline in disposable databases. Compare effective grants/RLS and execute the operational RPCs.
6. Only after provenance and both replay paths pass should the migration identity manifest be revised and the duplicate-version gate considered.

## Safety

- Both historical files remain unchanged.
- No migration was executed.
- No hosted schema, patient data, or migration ledger was modified.
- The duplicate remains an explicit replay blocker.
