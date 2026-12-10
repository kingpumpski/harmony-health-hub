# Hosted migration ledger body comparison — tranche 19 (2026-12-10)

## Scope and method

- Source commit: `a7dfc9493c2fc3255f71943267cf88f7a6c390c2`
- Candidate file slice: 181–190
- Distinct local candidate files fetched: 9
- Hosted ledger records / pairings: 10 / 10
- Normalized matches: 4
- Normalized differences: 6
- Fetch / normalization errors: 0 / 0

## Pair results

| Hosted version | Hosted ledger name | Local candidate | Result |
|---|---|---|---|
| `20261001222653` | `clinical_results_production_tranche` | `20261001230000_clinical_results_production_tranche.sql` | Difference |
| `20261002050540` | `appointment_schedulable_patient_directory` | `20261002050200_appointment_schedulable_patient_directory.sql` | Difference |
| `20261002053306` | `patient_history_readonly_facility_context` | `20261002053306_patient_history_readonly_facility_context.sql` | Match |
| `20261002065556` | `allow_superadmin_facility_context_override` | `20261002070000_allow_superadmin_facility_context_override.sql` | Difference |
| `20261002065703` | `allow_superadmin_facility_context_override` | `20261002070000_allow_superadmin_facility_context_override.sql` | Difference |
| `20261002065912` | `superadmin_patient_history_context_access` | `20261002071000_superadmin_patient_history_context_access.sql` | Difference |
| `20261002070402` | `enforce_superadmin_selected_facility_reads` | `20261002072000_enforce_superadmin_selected_facility_reads.sql` | Difference |
| `20261002102222` | `billing_workspace_summary` | `20261002102222_billing_workspace_summary.sql` | Match |
| `20261002111152` | `enforce_test_user_patient_read_facility_boundary` | `20261002111152_enforce_test_user_patient_read_facility_boundary.sql` | Match |
| `20261002114213` | `seed_synthetic_test_patient_fixture` | `20261002114213_seed_synthetic_test_patient_fixture.sql` | Match |

## Priority finding

One local migration, `20261002070000_allow_superadmin_facility_context_override.sql`, is paired with two separate hosted ledger records: `20261002065556` and `20261002065703`. Both hosted bodies differ from the local body and from each other by normalized length. This is an identity/provenance issue requiring exact statement-by-statement diff and immutable source-history recovery. Do not rewrite, merge, renumber, or choose a historical migration identity based on filename correlation alone.

The other differences concern clinical-results production workflow, appointment schedulable-patient directory, super-admin patient-history context access, and selected-facility read enforcement. The matches are patient-history read-only facility context, billing workspace summary, test-user patient read facility boundary, and synthetic test-patient fixture.

## Interpretation and disposition

Normalized equality is textual equality under the stated normalizer only, not PostgreSQL semantic equivalence or proof of deployment provenance. Evidence-only: no historical migration or hosted schema/ledger was changed; no migration was applied, reset, or replayed.
