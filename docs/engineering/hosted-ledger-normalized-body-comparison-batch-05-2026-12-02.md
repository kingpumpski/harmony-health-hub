# Hosted SQL ledger normalized-body comparison — batch 05

## Scope and method

This batch covers candidate files 97–108 of the 258-file candidate set (zero-based slice 96–108), compared with hosted ledger records sharing each candidate's exact version or normalized filename. The normalizer removes SQL comments and collapses whitespace outside quoted tokens, preserving quoted strings, identifiers, and dollar-quoted bodies. This is textual equality only, not proof of PostgreSQL semantic equivalence.

## Batch result

| Measure | Result |
|---|---:|
| Candidate files compared | 12 |
| Candidate-to-ledger comparisons | 12 |
| Normalized SQL body matches | 8 |
| Normalized SQL body mismatches | 4 |

## Comparison register

| Repository candidate | Hosted ledger version | Result |
|---|---|---|
| `20260929090000_harden_legacy_ward_visibility.sql` | `20260929062248` | Mismatch |
| `20260929100000_harden_ward_table_data_api_boundary.sql` | `20260929062847` | Match |
| `20260929100000_insurance_company_master_data.sql` | `20260929063756` | Match |
| `20260929102330_role_dashboard_kpi_semantic_alignment.sql` | `20260929102330` | Match |
| `20260929103000_harden_operational_workspace_search_path.sql` | `20260929063050` | Match |
| `20260929103000_service_catalogue_department_control.sql` | `20260929063454` | Match |
| `20260929110000_insurance_tariff_governance.sql` | `20260929063458` | Match |
| `20260929113000_reconcile_billing_canonical_tariffs.sql` | `20260929063506` | Match |
| `20260929120000_claim_invoice_reconciliation.sql` | `20260929064521` | Mismatch |
| `20260929121500_claim_reconciliation_read_context.sql` | `20260929063848` | Match |
| `20260929150000_canteen_dietary_operational_workspace.sql` | `20260929094721` | Mismatch |
| `20260929150000_patient_canonical_insurer_linkage.sql` | `20260929081044` | Mismatch |

## Engineering interpretation

The four textual mismatches touch legacy ward visibility, claim/invoice reconciliation, canteen dietary workspace, and canonical patient-insurer linkage. These should be reviewed against their subsequent hardening/repair migrations and a trusted deployed schema snapshot before assigning canonical identities. The canteen and patient-insurer entries share a timestamp in the repository; both files must be retained as distinct sources pending collision provenance review.

Eight matches establish normalized source-text equality for the listed pairs only. They do not establish application order or prove that a hosted database still has the exact state produced by those sources.

## Disposition

No migration was renamed, deleted, reordered, edited, or applied. No hosted migration ledger or database schema was modified. No PostgreSQL replay was run. The earlier first-60 checkpoint count discrepancy remains unresolved; this batch is independently reported and must not be folded into a cumulative total until that audit is complete.
