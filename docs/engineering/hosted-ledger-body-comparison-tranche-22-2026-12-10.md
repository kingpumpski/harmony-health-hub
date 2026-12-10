# Hosted migration ledger body comparison — tranche 22 (2026-12-10)

## Scope and result

- Repository / branch: `kingpumpski/harmony-health-hub` / `chore/forward-only-migration-governance`
- Source commit: `8ce8f539de3894c16b7a15f3490bbb8ecd878ebc`
- Candidate file slice: 211–220
- Candidate files fetched: 10
- Hosted ledger records compared: 10
- Pairings: 10
- Normalized matches: 7
- Normalized differences: 3
- Fetch errors: 0
- Normalization errors: 0

## Pair-level results

| Hosted version | Ledger name | Local candidate | Result | Local / hosted normalized chars |
|---|---|---|---|---:|
| `20261004190639` | `harden_additional_clinical_patient_writes` | `20261004204500_harden_additional_clinical_patient_writes.sql` | Difference | 11,778 / 11,178 |
| `20261004190925` | `revoke_public_execute_hardened_clinical_rpcs` | `20261004205500_revoke_public_execute_hardened_clinical_rpcs.sql` | Match | 1,270 / 1,270 |
| `20261004191059` | `optimize_medication_catalogue_rls_initplan` | `20261004211000_optimize_medication_catalogue_rls_initplan.sql` | Match | 273 / 273 |
| `20261004192110` | `harden_collect_lab_sample_search_path` | `20261004212500_harden_collect_lab_sample_search_path.sql` | Match | 2,419 / 2,419 |
| `20261004192252` | `harden_patient_hub_read_rpc_search_paths` | `20261004213500_harden_patient_hub_read_rpc_search_paths.sql` | Match | 1,015 / 1,015 |
| `20261004192823` | `harden_billing_meal_patient_facility_context` | `20261004220000_harden_billing_meal_patient_facility_context.sql` | Difference | 13,574 / 12,019 |
| `20261004193017` | `pin_patient_journey_wrappers_search_path` | `20261004221500_pin_patient_journey_wrappers_search_path.sql` | Match | 1,184 / 1,184 |
| `20261004193249` | `harden_direct_clinical_documentation_facility_context` | `20261004223000_harden_direct_clinical_documentation_facility_context.sql` | Match | 11,262 / 11,262 |
| `20261004193458` | `harden_remaining_direct_patient_write_wrappers` | `20261004224000_harden_remaining_direct_patient_write_wrappers.sql` | Difference | 7,540 / 7,545 |
| `20261004193612` | `harden_care_transition_handover_lab_approval` | `20261004225000_harden_care_transition_handover_lab_approval.sql` | Match | 4,645 / 4,645 |

## Difference triage

1. **`20261004190639` — clinical patient-write privilege boundary.** The local source contains five additional `REVOKE EXECUTE ... FROM PUBLIC` statements after authenticated grants; the hosted body moves directly to the PostgREST schema reload notification. This is an execution-privilege difference. Reconcile against exact historical source and current function ACLs; do not assume equivalence.
2. **`20261004192823` — billing/meal facility-context functions.** The meal-order function body diverges in the role-authorization section and the overall normalized body lengths differ substantially (13,574 vs 12,019). A function-by-function diff is required to determine whether authorization semantics or only body formatting differ. It is not classified as formatting-only.
3. **`20261004193458` — remaining direct patient-write wrappers.** The five-character delta occurs inside a dollar-quoted function body, whose contents are intentionally preserved by the normalizer. Initial divergence is around the `invoice_items` INSERT layout. This may be formatting-only, but a complete token-aware diff is required before classification.

## Method and interpretation

Quote-preserving SQL normalization: normalize line endings; remove line and nested block comments; collapse whitespace outside quoted tokens; fold ASCII case only outside quoted tokens; preserve quoted identifiers, string literals, escape strings and dollar-quoted bodies; join hosted statement arrays with semicolon/newline separators.

A normalized match means textual equality under this normalizer only. It does not prove PostgreSQL semantic equivalence, exact historical provenance, or that a local file was the artifact originally applied to the hosted database. A difference is a review flag, not authorization to edit or reorder a historical migration.

## Disposition

Evidence-only. No historical migration was changed. No hosted DDL, migration apply, reset, ledger repair, Auth/Storage change, extension install, or replay was performed.
