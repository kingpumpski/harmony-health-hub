# Hosted SQL ledger normalized-body comparison — batch 03

## Scope and method

This batch covers candidate files 73–84 of the 258-file candidate set (zero-based slice 72–84), compared against hosted ledger rows sharing each candidate's version or normalized filename. The normalizer strips SQL comments and collapses whitespace outside quoted tokens while preserving quoted strings, quoted identifiers, and dollar-quoted bodies. Results are textual equality only.

## Batch result

| Measure | Result |
|---|---:|
| Candidate files compared | 12 |
| Candidate-to-ledger comparisons | 12 |
| Normalized SQL body matches | 9 |
| Normalized SQL body mismatches | 3 |

## Comparison register

| Repository candidate | Hosted ledger version | Result |
|---|---|---|
| `20260926004458_fix_prepare_patient_bill_amount_ambiguity.sql` | `20260926004458` | Match |
| `20260926223601_billing_window_insurance_credit_receipt.sql` | `20260926235425` | Match |
| `20260926230000_fix_pay_selected_no_conflict.sql` | `20260926225635` | Match |
| `20260926233000_role_dashboard_server_summary.sql` | `20260926232847` | Mismatch |
| `20260927001500_dashboard_role_resolution_production_reconciliation.sql` | `20260927001253` | Match |
| `20260927073000_harden_patient_hub_clinical_snapshot_roles.sql` | `20260928124849` | Mismatch |
| `20260928145648_patient_scoped_triage_history.sql` | `20260928145648` | Match |
| `20260928170000_clinical_reference_values.sql` | `20260928171053` | Match |
| `20260928171200_harden_clinical_reference_audit_trigger.sql` | `20260928171108` | Match |
| `20260928183000_complete_triage_clinical_reference_coverage.sql` | `20260928172610` | Mismatch |
| `20260928185147_clinical_operations_lifecycle_role_parity.sql` | `20260928185147` | Match |
| `20260928210000_add_bmi_clinical_reference.sql` | `20260928220742` | Match |

## Disposition

The three mismatches are all same-name/different-version candidates. Their filename relationship is useful for provenance investigation but does not establish that the repository version is the deployed source or that the hosted record is a simple timestamp-only copy. Preserve both sources and inspect statement-level diffs and Git/deployment history before assigning canonical identity.

No SQL file, hosted ledger entry, or database schema was modified. No migration was applied or replayed. The first 60-candidate checkpoint's aggregate mismatch count remains under audit; this batch is reported independently.
