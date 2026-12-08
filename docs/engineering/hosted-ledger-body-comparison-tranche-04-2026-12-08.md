# Hosted ledger body comparison — tranche 04

Branch head: `a2f7adba680b6b16a6e44122dff9aca712e392c5`  
Ledger records: 417  
Active migration files: 712  
Candidate files: 258  
Candidate-to-ledger pairs: 261  
Files fetched: 10  
Comparisons: 10  
Normalized matches: 7  
Normalized differences: 3

Normalization strips comments, collapses whitespace and folds ASCII case only outside quoted tokens; quoted identifiers, strings and dollar-quoted bodies remain opaque. Normalized textual equality is not deployment provenance or semantic proof.

| Candidate | Hosted version | Hosted name | Version match | Name match | Body result |
|---|---|---|---:|---:|---|
| `20260918100000_maternity_read_workspace.sql` | 20260918072351 | maternity_read_workspace | No | Yes | normalized_match |
| `20260918143000_operational_workspace_security_bridge.sql` | 20260918085811 | operational_workspace_security_bridge | No | Yes | normalized_difference |
| `20260918163330_add_remaining_runtime_fk_indexes.sql` | 20260918163330 | add_remaining_runtime_fk_indexes_20260918 | Yes | No | normalized_match |
| `20260918163430_optimize_remaining_auth_rls_initplans_20260918.sql` | 20260918163526 | optimize_remaining_auth_rls_initplans_20260918 | No | Yes | normalized_match |
| `20260918171000_optimize_remaining_auth_rls_initplans_20260918.sql` | 20260918163526 | optimize_remaining_auth_rls_initplans_20260918 | No | Yes | normalized_difference |
| `20260918170000_harden_service_order_actor_boundary_20260918.sql` | 20260918164042 | harden_service_order_actor_boundary_20260918 | No | Yes | normalized_difference |
| `20260918172000_optimize_service_order_event_rls_initplan_20260918.sql` | 20260918164759 | optimize_service_order_event_rls_initplan_20260918 | No | Yes | normalized_match |
| `20260918173000_tighten_clinical_admission_anesthetic_rls_20260918.sql` | 20260918221434 | tighten_clinical_admission_anesthetic_rls_20260918 | No | Yes | normalized_match |
| `20260918180000_bind_anesthetic_clearance_actor_20260918.sql` | 20260918222218 | bind_anesthetic_clearance_actor_20260918 | No | Yes | normalized_match |
| `20260918181500_consolidate_overlapping_select_rls_20260918.sql` | 20260918222257 | consolidate_overlapping_select_rls_20260918 | No | Yes | normalized_match |

Fetch errors: 0
