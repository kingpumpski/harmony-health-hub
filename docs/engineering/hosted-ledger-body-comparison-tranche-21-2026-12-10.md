# Hosted migration ledger body comparison — tranche 21 (2026-12-10)

## Scope and method

- Source commit: `d364bf92daa56080c18fd531e08c1d2db9257b2f`
- Candidate file slice: 201–210
- Local files / hosted rows / pairings: 10 / 10 / 10
- Normalized matches: 5
- Normalized differences: 5
- Fetch / normalization errors: 0 / 0

## Pair results

| Hosted version | Hosted ledger name | Local candidate | Result |
|---|---|---|---|
| `20261003094845` | `harden_insurance_claim_facility_boundaries` | `20261003111500_harden_insurance_claim_facility_boundaries.sql` | Match |
| `20261004184727` | `harden_notification_feature_flag_user_scope` | `20261004180000_harden_notification_feature_flag_user_scope.sql` | Match |
| `20261004184838` | `refine_notification_feature_flag_admin_scope` | `20261004181000_refine_notification_feature_flag_admin_scope.sql` | Match |
| `20261004185011` | `pin_create_ward_unit_wrapper_search_path` | `20261004183000_pin_create_ward_unit_wrapper_search_path.sql` | Match |
| `20261004185307` | `harden_clinical_creation_facility_context` | `20261004184500_harden_clinical_creation_facility_context.sql` | Difference |
| `20261004185459` | `harden_appointment_inpatient_maternity_facility_context` | `20261004191500_harden_appointment_inpatient_maternity_facility_context.sql` | Difference |
| `20261004185636` | `pin_create_admission_workflow_search_path` | `20261004193000_pin_create_admission_workflow_search_path.sql` | Match |
| `20261004185913` | `harden_remaining_clinical_workflows_v2` | `20261004200500_harden_remaining_clinical_workflows_v2.sql` | Difference |
| `20261004185957` | `correct_discharge_facility_assert_order` | `20261004201500_correct_discharge_facility_assert_order.sql` | Difference |
| `20261004190241` | `reconcile_legacy_test_patients_to_harmony_test_facility` | `20261004203000_reconcile_legacy_test_patients_to_harmony_test_facility.sql` | Difference |

## Engineering triage

Five differences remain, affecting:
- Clinical creation facility context.
- Appointment, inpatient and maternity facility context.
- Remaining clinical workflow hardening.
- Discharge facility assertion ordering.
- Legacy test-patient reconciliation to the Harmony test facility.

These touch clinical entry, patient/encounter attribution and facility boundaries. Review exact statement diffs and current live catalog behavior before considering a forward-only correction. The five matches are insurance-claim facility boundaries, notification feature-flag user/admin scopes, ward-unit wrapper search path, and admission workflow search path.

## Interpretation and disposition

Normalized equality is textual equality under the stated normalizer only, not PostgreSQL semantic equivalence or proof of deployment provenance. Evidence-only: no historical migration or hosted schema/ledger was changed; no migration was applied, reset, or replayed.
