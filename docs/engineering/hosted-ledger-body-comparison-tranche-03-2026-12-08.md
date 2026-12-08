# Hosted ledger body comparison — tranche 03

Branch head: `ccbe0c21c1e6a4dfed1e36ffa9eb5b50cb7a38ea`  
Ledger records: 417  
Active migration files: 712  
Candidate files: 258  
Candidate-to-ledger pairs: 261  
Files fetched: 10  
Comparisons: 10  
Normalized matches: 7  
Normalized differences: 3

Normalization preserves quoted identifiers, string literals and dollar-quoted bodies; removes comments; collapses whitespace; and folds ASCII case only outside quoted tokens. This does not prove deployment provenance or PostgreSQL semantic equivalence.

| Candidate | Hosted version | Hosted name | Version match | Name match | Body result |
|---|---|---|---:|---:|---|
| `20260917223000_discharge_billing_reconciliation_rpc.sql` | 20260918064522 | discharge_billing_reconciliation_rpc | No | Yes | normalized_match |
| `20260917230000_discharge_insurance_claim_bridge.sql` | 20260918064528 | discharge_insurance_claim_bridge | No | Yes | normalized_match |
| `20260917233000_insurance_claim_lifecycle_reconciliation.sql` | 20260918064630 | insurance_claim_lifecycle_reconciliation | No | Yes | normalized_difference |
| `20260917240000_financial_settlement_notifications.sql` | 20260918064639 | financial_settlement_notifications | No | Yes | normalized_match |
| `20260917241000_consolidate_insurance_settlement_notifications.sql` | 20260918064645 | consolidate_insurance_settlement_notifications | No | Yes | normalized_match |
| `20260918060000_add_radiologist_role.sql` | 20260918064652 | add_radiologist_role | No | Yes | normalized_match |
| `20260918070000_staff_patient_notification_access_bridge.sql` | 20260918064659 | staff_patient_notification_access_bridge | No | Yes | normalized_match |
| `20260918073000_pharmacy_read_workspace_security_bridge.sql` | 20260918073627 | pharmacy_read_workspace_security_bridge | No | Yes | normalized_match |
| `20260918073500_laboratory_read_workspace_security_bridge.sql` | 20260918073713 | laboratory_read_workspace_security_bridge | No | Yes | normalized_difference |
| `20260918074000_emergency_read_workspace_security_bridge.sql` | 20260918084852 | emergency_read_workspace_security_bridge | No | Yes | normalized_difference |

Fetch errors: 0
