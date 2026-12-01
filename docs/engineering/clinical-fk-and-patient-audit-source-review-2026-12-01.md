# Clinical FK and patient-audit source review — 2026-12-01

## Scope

Read-only review of the governance-branch migrations:

- `20261127102000_reconcile_clinical_module_foreign_keys.sql`
- `20261127104000_harden_patient_audit_privacy_and_facility_access.sql`

Compared against the current `main` source definitions for the relevant clinical and audit tables, including:

- `20260911230000_phase1_patient_hub_audit_documents.sql`
- `20260912002000_phase5_patient_audit_retention.sql`
- `20260912200000_phase5_lab_catalogue_and_audit.sql`
- `20260912024500_global_hims_inpatient_emergency_theatre_insurance.sql`
- `20260912023000_global_medication_administration.sql`
- `20260924142000_harden_inpatient_bidirectional_link_integrity.sql`

This is a static source review, not a database replay or a live schema inspection.

## Clinical foreign-key reconciliation

The proposed migration checks for orphans before adding and validating constraints. This is the correct fail-closed pattern for preserving clinical history. The source definitions indicate that two of its four target links are already represented by inline foreign keys in the inpatient/emergency migration:

- `emergency_cases.patient_id -> patients.id` (`ON DELETE SET NULL`)
- `transfusion_records.patient_id -> patients.id` (`ON DELETE CASCADE`) in the current `global_hims_inpatient_emergency_theatre_insurance` source

The proposed migration's expected constraint names match PostgreSQL's default names for these inline constraints, so its name checks should skip adding duplicates when this exact schema lineage is replayed. That expectation still needs confirmation against the actual canonical bootstrap and any legacy environment that may have different constraint names.

The other two links fill apparent gaps in the source definitions:

- `medication_administrations.prescription_id -> prescriptions.id` (`ON DELETE SET NULL`)
- `ward_beds.admission_id -> admissions.id` (`ON DELETE RESTRICT`)

The ward-bed link complements the branch-only inpatient consistency trigger in `20260924142000_harden_inpatient_bidirectional_link_integrity.sql`. Before approval, validate that the canonical `admissions` key and all four columns have compatible UUID types, that no unexpected constraint with a different name already exists, and that orphan preflight reports are clean. The new indexes are appropriate supporting indexes for these FK columns.

**Disposition:** no immediate static blocker identified in the FK migration, but require canonical-bootstrap replay and existing-install upgrade tests. Do not execute the orphan preflight or DDL against the hosted project as part of this review.

## Patient-audit migration: confirmed delete-path defect

The current source creates two separate patient audit stores:

1. `patient_audit`, whose established columns include `patient_id`, `actor_user_id`, `operation`, `changed_fields`, `old_record`, `new_record`, and `occurred_at`.
2. `patient_audit_log`, whose established columns include `patient_id`, `changed_by`, `action`, `changed_at`, `old_record`, `new_record`, and `changed_fields`.

The governance migration correctly restores these distinct column contracts and removes full old/new patient-row snapshots from future trigger writes. It also adds a facility-scoped read policy for the Patient Hub log and removes direct client write privileges.

However, both replacement trigger functions still attempt to insert the deleted patient's former UUID into an audit row during an AFTER DELETE trigger:

- `audit_patient_changes()` writes `CASE WHEN TG_OP = 'DELETE' THEN OLD.id ELSE NEW.id END` into `patient_audit_log.patient_id`.
- `audit_patient_change()` writes the same deleted patient UUID into `patient_audit.patient_id`.

Both audit tables have a patient foreign key configured with `ON DELETE SET NULL` in the established lineage. In an AFTER DELETE trigger, the patient row is already being deleted; inserting a new audit row with the now-nonexistent patient UUID violates that foreign key. The FK's `ON DELETE SET NULL` action does not rescue a newly inserted child row that already references a missing parent. Therefore patient deletion can fail, contrary to the migration comment that deletion audit events should be preserved.

**Required correction before approval:** for DELETE events, store `NULL` in the nullable audit `patient_id` column while retaining the event, actor, operation, and changed-field marker. If durable patient linkage is required after deletion, use a separate non-FK immutable patient identifier/snapshot designed for that purpose; do not keep a dangling FK value. Add regression tests that delete a patient under the actual trigger owner/RLS setup and assert the audit event is retained with nullable patient linkage. Also test INSERT/UPDATE/DELETE for both trigger functions and verify no full row values are copied into future snapshots.

## Additional validation requirements

1. Replay the audit migration after the canonical patient-audit table definitions and the retention migration; verify the function body compiles against the actual columns.
2. Verify both patient audit triggers are attached exactly once after all historical trigger migrations.
3. Confirm trigger execution still works after direct EXECUTE is revoked from PUBLIC, anon and authenticated; trigger invocation should be tested through real authenticated DML, not by directly calling the trigger functions.
4. Confirm the new `patient_audit_log` policy denies cross-facility reads and grants only the intended clinical/admin roles.
5. Test DELETE with RLS and FK enforcement enabled, including audit actor attribution when `auth.uid()` is null for administrative maintenance.
6. Run a clean bootstrap and an existing-install upgrade separately; inspect constraint names and orphan counts in disposable databases.

## Safety and disposition

- The audit DELETE defect is a **blocking source defect** for this migration as currently written.
- The FK migration remains a candidate pending canonical and upgrade replay.
- No SQL was changed or executed.
- No production data, schema, or hosted migration ledger was modified.
