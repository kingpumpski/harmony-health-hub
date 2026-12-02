# Hosted SQL ledger normalized-body comparison — progress 2026-12-02

## Scope and method

- Hosted SQL ledger export: 417 records, 2,571,885 bytes.
- Export SHA-256 recorded at intake: `e59f041cd50da1256d42eee66096141e343dd7fc1bc17efa28b641adcd617a69`.
- Governance-branch filename-candidate set: 258 distinct SQL files.
- This progress checkpoint covers the first 60 candidate files in deterministic version/path order against ledger records sharing the candidate's version or normalized filename. Those 60 files produced 62 candidate-to-ledger comparisons because two repository files each mapped to two hosted rows with the same normalized name.
- Current normalization removes SQL line/block comments, collapses whitespace, and folds ASCII case in unquoted SQL text. Quoted strings, quoted identifiers, and dollar-quoted bodies are preserved. This is textual normalized equality, not PostgreSQL semantic equivalence. The original first-60 figures below predate the latest case-folding correction and have not yet been recomputed.
- Comparison code: `scripts/compare-sql-ledger-sources.mjs`. The comparison here was run against the uploaded statement-array export, not merely `migration-ledger-baseline.json`.

## Batch result

| Measure | Result |
|---|---:|
| Candidate files compared | 60 / 258 |
| Candidate-to-ledger comparisons | 62 |
| Normalized SQL body matches | 36 |
| Normalized SQL body mismatches | 26 |
| Remaining candidate files | 198 |

A match is evidence that the current repository SQL text normalizes identically to a hosted ledger statement array. It is not proof of the exact original file path, deployment order, or whether the hosted record was applied before/after another record. In particular, the same local SQL body matching two distinct hosted versions demonstrates repeated hosted content, not an ordering decision.

## Mismatch register

All rows below had a same-name or same-version filename candidate but did **not** have normalized SQL-body equality in this comparison. The `same version` column distinguishes version-aligned filename candidates from renamed/re-timestamped candidates.

| Repository candidate | Hosted version | Same version | Local / hosted normalized characters |
|---|---|---:|---:|
| `20260916100000_harden_service_order_override_and_release_contract.sql` | `20260916094245` | No | 4264 / 4233 |
| `20260916110000_optimize_rls_auth_uid_initplans.sql` | `20260916103904` | No | 1904 / 1537 |
| `20260916112000_harden_internal_trigger_function_execute_boundary.sql` | `20260916105508` | No | 90 / 90 |
| `20260917150000_clinical_admission_referral_document_lifecycle.sql` | `20260918064407` | No | 10083 / 9959 |
| `20260917163000_admission_override_queue_reconciliation.sql` | `20260918064451` | No | 4818 / 4813 |
| `20260917170000_billing_tariff_adjustment_workflow.sql` | `20260918064501` | No | 8030 / 7935 |
| `20260917233000_insurance_claim_lifecycle_reconciliation.sql` | `20260918064630` | No | 3619 / 3334 |
| `20260918073500_laboratory_read_workspace_security_bridge.sql` | `20260918073713` | No | 2050 / 2116 |
| `20260918074000_emergency_read_workspace_security_bridge.sql` | `20260918084852` | No | 1314 / 1297 |
| `20260918143000_operational_workspace_security_bridge.sql` | `20260918085811` | No | 6259 / 5926 |
| `20260918170000_harden_service_order_actor_boundary_20260918.sql` | `20260918164042` | No | 1772 / 1745 |
| `20260918171000_optimize_remaining_auth_rls_initplans_20260918.sql` | `20260918163526` | No | 4747 / 2669 |
| `20260919054029_atomic_admin_role_update.sql` | `20260919054029` | Yes | 1444 / 1444 |
| `20260919054032_tighten_exposed_security_definers.sql` | `20260919054032` | Yes | 4467 / 4472 |
| `20260919054832_reconcile_canonical_service_tariff_codes.sql` | `20260919054832` | Yes | 918 / 926 |
| `20260919055127_reconcile_remaining_canonical_service_tariff_codes.sql` | `20260919055127` | Yes | 831 / 831 |
| `20260919055741_align_admission_override_with_canonical_facility_configuration.sql` | `20260919055443` | No | 4490 / 4697 |
| `20260921084058_add_patient_hub_clinical_snapshot.sql` | `20260921084058` | Yes | 2951 / 3078 |
| `20260921100000_clinical_read_context_linkage_hardening_clean.sql` | `20260921054344` | No | 7223 / 6262 |
| `20260921103000_notification_queue_worker_auth_fix.sql` | `20260921055221` | No | 1136 / 894 |
| `20260921121000_post_merge_runtime_role_lookup_fix.sql` | `20260921064730` | No | 10819 / 9708 |
| `20260924232338_inpatient_transfer_movement_integrity.sql` | `20260924232338` | Yes | 76926 / 74458 |
| `20260925092128_scope_report_policy_authorization_helpers.sql` | `20260925092128` | Yes | 4128 / 2006 |
| `20260925115745_encounter_lifecycle_amendments.sql` | `20260925115745` | Yes | 16249 / 17960 |
| `20260925134409_clinical_encounter_continuity_configuration.sql` | `20260925134409` | Yes | 12000 / 12240 |
| `20260925141721_harden_clinical_order_linkage_and_result_notifications.sql` | `20260925141721` | Yes | 5879 / 6195 |
| `20260925145941_lab_result_attention_deeplink.sql` | `20260925145941` | Yes | 2690 / 2947 |

**Audit warning:** the mismatch register contains 27 rows, while the summary table reports 26 mismatches; the register's earlier explanatory note also incorrectly stated 19 mismatch pairs. The improved normalizer may change one or more classifications, but no revised first-60 run has yet established the corrected count. Treat the aggregate match/mismatch counts and this register as provisional until the first 60 files are re-run and reconciled pair-by-pair. Preserve each candidate-to-ledger comparison as a distinct row; do not collapse by filename.

## Required disposition

1. Do not overwrite repository SQL from the hosted export or promote any reconstructed SQL into `supabase/migrations/`.
2. For every mismatch, inspect statement-level diffs and recover the original applied source from Git history/deployment artifacts where possible.
3. Where same-name content appears under multiple hosted versions, establish whether the records are intentional repeated applications, corrected copies, or later renumbering before assigning any canonical identity.
4. Re-run the first 60 candidate files and reconcile the mismatch register before publishing cumulative match/mismatch totals. Batch 02 is recorded separately in `hosted-ledger-normalized-body-comparison-batch-02-2026-12-02.md` (12 files, 12 comparisons, 11 textual matches, 1 textual mismatch).
4. Treat same-version/body-mismatch rows as higher-priority provenance investigations; the timestamp alone is not reliable evidence of content identity.
5. Continue through the remaining 210 candidates, then produce the complete machine-readable comparison artifact and review the 21 duplicate timestamp groups against the resulting provenance evidence.

No hosted migration ledger, schema, or database was modified. No migration was applied or replayed by this comparison.
