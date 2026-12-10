# Hosted migration ledger body comparison — tranche 17 (2026-12-10)

## Scope and method

- Branch: `chore/forward-only-migration-governance`
- Source commit: `37de3e8a8b883991b6865e1a4799460e755d6ce4`
- Candidate file slice: 161–170
- Hosted records / local files / pairings: 10 / 10 / 10
- Normalized matches: 3
- Normalized differences: 7
- Fetch errors: 0
- Normalization errors: 0

The comparison uses the repository's quote-preserving SQL normalizer: normalize line endings; remove line and nested block comments; collapse whitespace outside quoted tokens; fold ASCII case only outside quoted tokens; preserve quoted identifiers, string literals, escape strings and dollar-quoted bodies. Hosted statement arrays are joined with semicolon/newline separators.

## Pair results

| Hosted version | Hosted ledger name | Local candidate | Result |
|---|---|---|---|
| `20261001102331` | `harden_patient_clinical_ai_billing_context` | `20261001102331_harden_patient_clinical_ai_billing_context.sql` | Difference |
| `20261001104509` | `harden_start_appointment_encounter_facility_context` | `20261001104509_harden_start_appointment_encounter_facility_context.sql` | Difference |
| `20261001104701` | `harden_encounter_submit_imaging_facility_context` | `20261001104701_harden_encounter_submit_imaging_facility_context.sql` | Difference |
| `20261001145619` | `harden_service_order_patient_encounter_facility_lineage` | `20261001145619_harden_service_order_patient_encounter_facility_lineage.sql` | Difference |
| `20261001145709` | `index_medication_alert_acknowledger_fk` | `20261001145709_index_medication_alert_acknowledger_fk.sql` | Match |
| `20261001151540` | `20261001173000_harden_outside_lab_document_facility_context` | `20261001151540_harden_outside_lab_document_facility_context.sql` | Difference |
| `20261001151542` | `20261001173100_harden_insurance_claim_facility_context` | `20261001151542_harden_insurance_claim_facility_context.sql` | Difference |
| `20261001152336` | `20261001152000_harden_service_order_trigger_execute_boundary` | `20261001152336_harden_service_order_trigger_execute_boundary.sql` | Match |
| `20261001152358` | `20261001152100_lock_internal_trigger_function_execute_grants` | `20261001152358_lock_internal_trigger_function_execute_grants.sql` | Match |
| `20261001152608` | `20261001154500_harden_pharmacy_care_transition_document_boundaries` | `20261001152608_harden_pharmacy_care_transition_document_boundaries.sql` | Difference |

## Triage priority

The seven body differences cover patient clinical/AI/billing context, appointment and imaging facility context, service-order patient/encounter facility lineage, outside-laboratory document facility context, insurance-claim facility context, and pharmacy/care-transition/document boundaries. These are authorization and facility-attribution-sensitive areas. Treat them as source-diff investigations, not as permission to overwrite or renumber historical migrations.

The four rows whose hosted ledger names contain embedded timestamp-like prefixes are retained under the existing normalized-name pairing rule. That pairing is a correlation lead, not proof that the local filename is the original deployed artifact.

## Interpretation and disposition

A normalized match is textual equality under the stated normalizer only. It does not establish PostgreSQL semantic equivalence, exact historical source identity, or deployment provenance. Each of the seven differences requires exact source-level review against the hosted statements and immutable source history before a corrective migration is designed.

Evidence-only tranche: no migration source files were changed; no hosted DDL, migration apply, ledger repair, reset, Auth/Storage setting change, extension install, or replay was performed.
