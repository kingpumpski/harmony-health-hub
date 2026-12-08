# Hosted ledger body comparison — tranche 02

Branch head: `00e3cbd7c5e45be1b8a15ba9bdfdb58111376614`  
Ledger records: 417  
Active migration files: 712  
Candidate files: 258  
Candidate-to-ledger pairs: 261  
Files fetched: 10  
Comparisons: 10  
Normalized matches: 7  
Normalized differences: 3

Uses quote-preserving SQL normalization: comments removed; whitespace collapsed; ASCII case folded only outside quoted tokens; quoted identifiers, string literals and dollar-quoted bodies preserved. Normalized textual equality does not prove deployment provenance or PostgreSQL semantic equivalence.

| Candidate | Hosted version | Hosted name | Version match | Name match | Body result |
|---|---|---|---:|---:|---|
| `20260917150000_clinical_admission_referral_document_lifecycle.sql` | 20260918064407 | clinical_admission_referral_document_lifecycle | No | Yes | normalized_difference |
| `20260917151000_facility_financial_override_configuration.sql` | 20260918064421 | facility_financial_override_configuration | No | Yes | normalized_match |
| `20260917152000_specialist_referral_queue_security.sql` | 20260918064426 | specialist_referral_queue_security | No | Yes | normalized_match |
| `20260917153000_encounter_workflow_workspace_rpc.sql` | 20260918064432 | encounter_workflow_workspace_rpc | No | Yes | normalized_match |
| `20260917154000_default_streamlined_clinical_routing.sql` | 20260918064438 | default_streamlined_clinical_routing | No | Yes | normalized_match |
| `20260917160000_specialist_referral_appointment_bridge.sql` | 20260918064444 | specialist_referral_appointment_bridge | No | Yes | normalized_match |
| `20260917163000_admission_override_queue_reconciliation.sql` | 20260918064451 | admission_override_queue_reconciliation | No | Yes | normalized_difference |
| `20260917170000_billing_tariff_adjustment_workflow.sql` | 20260918064501 | billing_tariff_adjustment_workflow | No | Yes | normalized_difference |
| `20260917200000_imaging_result_clinician_notification.sql` | 20260918064509 | imaging_result_clinician_notification | No | Yes | normalized_match |
| `20260917210000_discharge_accounts_reconciliation_handoff.sql` | 20260918064515 | discharge_accounts_reconciliation_handoff | No | Yes | normalized_match |

Fetch errors: 0
