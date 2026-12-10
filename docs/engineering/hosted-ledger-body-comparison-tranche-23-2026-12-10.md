# Hosted migration ledger body comparison — tranche 23 (2026-12-10)

## Scope and result

- Repository / branch: `kingpumpski/harmony-health-hub` / `chore/forward-only-migration-governance`
- Source commit: `8f33c4ad4de26f44bd37b59d5e9460b088a81fdb`
- Candidate file slice: 221–230
- Candidate files fetched: 10
- Hosted ledger records compared: 10
- Pairings: 10
- Normalized matches: 8
- Normalized differences: 2
- Fetch errors: 0
- Normalization errors: 0

## Pair-level results

| Hosted version | Ledger name | Local candidate | Result | Local / hosted normalized chars |
|---|---|---|---|---:|
| `20261004193700` | `pin_remaining_patient_ai_billing_wrappers` | `20261004231000_pin_remaining_patient_ai_billing_wrappers.sql` | Match | 1,784 / 1,784 |
| `20261004193804` | `harden_alert_ack_and_ai_report_completion` | `20261004233000_harden_alert_ack_and_ai_report_completion.sql` | Match | 2,986 / 2,986 |
| `20261004193947` | `harden_fertility_maternity_transfusion_theatre_workflows` | `20261004234000_harden_fertility_maternity_transfusion_theatre_workflows.sql` | Difference | 7,327 / 7,329 |
| `20261004194104` | `harden_ai_lab_patient_read_workflows` | `20261004240000_harden_ai_lab_patient_read_workflows.sql` | Match | 5,084 / 5,084 |
| `20261004194159` | `harden_operational_workspace_read_boundaries` | `20261004241000_harden_operational_workspace_read_boundaries.sql` | Match | 1,715 / 1,715 |
| `20261004194337` | `harden_referral_notification_insurance_reads` | `20261004242000_harden_referral_notification_insurance_reads.sql` | Match | 1,016 / 1,016 |
| `20261004194525` | `harden_notification_consent_device_boundaries` | `20261004243000_harden_notification_consent_device_boundaries.sql` | Match | 857 / 857 |
| `20261004194659` | `harden_remaining_notification_insurance_security_definer_boundaries` | `20261004244500_harden_remaining_notification_insurance_security_definer_boundaries.sql` | Match | 1,985 / 1,985 |
| `20261004194845` | `harden_maternity_operational_workspace_search_paths` | `20261004250000_harden_maternity_operational_workspace_search_paths.sql` | Match | 9,842 / 9,842 |
| `20261004201331` | `extend_encounter_submission_system_superuser` | `20261004254500_extend_encounter_submission_system_superuser.sql` | Difference | 4,683 / 4,405 |

## Difference triage

1. **`20261004193947` — fertility, maternity, transfusion and theatre workflows.** The first divergence is a line break between an INSERT column list and its VALUES clause inside a dollar-quoted function body. The two-character delta is consistent with preserved body whitespace. No semantic difference is established, so it remains recorded as a normalized difference until complete source verification.
2. **`20261004201331` — encounter submission system-superuser extension.** The `submit_encounter_workflow` function body differs in declaration/layout and has a 278-character normalized-length delta. A complete function-body diff is required, including role authorization, superuser checks, facility context, referral behavior and execution grants. Do not classify this as formatting-only.

## Method and interpretation

Quote-preserving SQL normalization: normalize line endings; remove line and nested block comments; collapse whitespace outside quoted tokens; fold ASCII case only outside quoted tokens; preserve quoted identifiers, string literals, escape strings and dollar-quoted bodies; join hosted statement arrays with semicolon/newline separators.

A normalized match means textual equality under this normalizer only. It does not prove PostgreSQL semantic equivalence, exact historical provenance, or that a local file was the artifact originally applied to the hosted database. A difference is a review flag, not authorization to edit or reorder a historical migration.

## Disposition

Evidence-only. No historical migration was changed. No hosted DDL, migration apply, reset, ledger repair, Auth/Storage change, extension install, or replay was performed.
