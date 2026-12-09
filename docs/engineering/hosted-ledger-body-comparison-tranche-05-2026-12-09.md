# Hosted ledger body comparison — tranche 05

Branch head: `c1aef69bcf87934219645e337ccf9063da5b2dab`  
Ledger records: 417  
Active migration files: 712  
Candidate files: 258  
Candidate-to-ledger pairs: 261  
Files fetched: 10  
Comparisons: 10  
Normalized matches: 3  
Normalized differences: 7

Quote-preserving SQL normalization removes comments, collapses whitespace, and folds ASCII case only outside quoted tokens. Quoted identifiers, strings, and dollar-quoted bodies remain preserved. Normalized textual equality is not PostgreSQL semantic equivalence or deployment provenance.

| Candidate | Hosted version | Hosted name | Version match | Name match | Body result |
|---|---|---|---:|---:|---|
| `20260919054029_atomic_admin_role_update.sql` | 20260919054029 | atomic_admin_role_update | Yes | Yes | normalized_difference |
| `20260919054032_tighten_exposed_security_definers.sql` | 20260919054032 | tighten_exposed_security_definers | Yes | Yes | normalized_difference |
| `20260919054832_reconcile_canonical_service_tariff_codes.sql` | 20260919054832 | reconcile_canonical_service_tariff_codes | Yes | Yes | normalized_difference |
| `20260919055127_reconcile_remaining_canonical_service_tariff_codes.sql` | 20260919055127 | reconcile_remaining_canonical_service_tariff_codes | Yes | Yes | normalized_match |
| `20260919055741_align_admission_override_with_canonical_facility_configuration.sql` | 20260919055443 | align_admission_override_with_canonical_facility_configuration | No | Yes | normalized_difference |
| `20260921084058_add_patient_hub_clinical_snapshot.sql` | 20260921084058 | add_patient_hub_clinical_snapshot | Yes | Yes | normalized_difference |
| `20260921084116_lock_patient_hub_clinical_snapshot_execute.sql` | 20260921084116 | lock_patient_hub_clinical_snapshot_execute | Yes | Yes | normalized_match |
| `20260921100000_clinical_read_context_linkage_hardening_clean.sql` | 20260921054344 | clinical_read_context_linkage_hardening_clean | No | Yes | normalized_difference |
| `20260921103000_notification_queue_worker_auth_fix.sql` | 20260921055221 | notification_queue_worker_auth_fix | No | Yes | normalized_difference |
| `20260921120000_post_merge_runtime_patient_history_rpcs.sql` | 20260928124839 | post_merge_runtime_patient_history_rpcs | No | Yes | normalized_match |

Fetch errors: 0

## Disposition

Seven normalized differences require source-level triage against the exact hosted statement bodies. No historical migration was renamed, overwritten, reordered, or replayed.
