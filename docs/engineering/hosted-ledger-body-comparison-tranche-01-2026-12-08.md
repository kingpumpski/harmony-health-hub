# Hosted ledger body comparison — tranche 01

Branch head: `e4136f9d2e468edb6c0094645eb0a28dd55791e2`  
Ledger records: 417  
Active migration files: 712  
Candidate files: 258  
Candidate-to-ledger pairs: 261  
Files fetched: 10  
Comparisons: 12  
Normalized matches: 10  
Normalized differences: 2

Normalization removes SQL comments and collapses whitespace; folds ASCII case only outside quoted tokens; preserves quoted identifiers, string literals and dollar-quoted bodies. This is normalized textual equality, not PostgreSQL semantic equivalence or proof of deployment provenance.

| Candidate | Hosted version | Hosted name | Version match | Name match | Body result |
|---|---|---|---:|---:|---|
| `20260916100000_harden_service_order_override_and_release_contract.sql` | 20260916094245 | harden_service_order_override_and_release_contract | No | Yes | normalized_difference |
| `20260916103212_add_missing_foreign_key_indexes.sql` | 20260916103212 | add_missing_foreign_key_indexes | Yes | Yes | normalized_match |
| `20260916110000_optimize_rls_auth_uid_initplans.sql` | 20260916103904 | optimize_rls_auth_uid_initplans | No | Yes | normalized_difference |
| `20260916112000_harden_internal_trigger_function_execute_boundary.sql` | 20260916105508 | harden_internal_trigger_function_execute_boundary | No | Yes | normalized_match |
| `20260916113000_harden_authorization_helper_execute_boundary.sql` | 20260916110729 | harden_authorization_helper_execute_boundary | No | Yes | normalized_match |
| `20260916114500_harden_record_system_audit_execute_boundary.sql` | 20260916205934 | harden_record_system_audit_execute_boundary | No | Yes | normalized_match |
| `20260917073704_normalize_multiple_permissive_rls_policies.sql` | 20260917073704 | normalize_multiple_permissive_rls_policies | Yes | Yes | normalized_match |
| `20260917120000_expand_master_data_migration_and_legacy_records.sql` | 20260917112143 | expand_master_data_migration_and_legacy_records | No | Yes | normalized_match |
| `20260917120500_add_reference_data_import_rpcs.sql` | 20260917112203 | add_reference_data_import_rpcs | No | Yes | normalized_match |
| `20260917120000_expand_master_data_migration_and_legacy_records.sql` | 20260918064318 | expand_master_data_migration_and_legacy_records | No | Yes | normalized_match |
| `20260917120500_add_reference_data_import_rpcs.sql` | 20260918064331 | add_reference_data_import_rpcs | No | Yes | normalized_match |
| `20260917130000_legacy_migration_reconciliation_approval.sql` | 20260918064345 | legacy_migration_reconciliation_approval | No | Yes | normalized_match |

Fetch errors: 0
