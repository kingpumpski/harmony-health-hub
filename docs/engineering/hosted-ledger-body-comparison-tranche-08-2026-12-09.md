# Hosted migration ledger body-comparison tranche 08 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `51e2a26a558325e344259b2dc798273e657eeba8`
- Candidate file slice: 71–80
- Hosted source: read-only `supabase_migrations.schema_migrations` statement arrays

## Results

| Measure | Count |
|---|---:|
| Candidate files | 10 |
| Pair comparisons | 10 |
| Normalized matches | 8 |
| Normalized differences | 2 |
| Normalization errors | 0 |
| Fetch errors | 0 |

## Pair-level dispositions

| Candidate file | Hosted version | Identity | Body status |
|---|---|---|---|
| `20260926002122_appointment_clinician_rpc_execute_hardening.sql` | `20260926002122` | exact-version-and-name | normalized-sql-match |
| `20260926003937_harden_report_generation_rls_policies.sql` | `20260926003937` | exact-version-and-name | normalized-sql-match |
| `20260926004458_fix_prepare_patient_bill_amount_ambiguity.sql` | `20260926004458` | exact-version-and-name | normalized-sql-match |
| `20260926223601_billing_window_insurance_credit_receipt.sql` | `20260926235425` | same-name-different-version | normalized-sql-match |
| `20260926230000_fix_pay_selected_no_conflict.sql` | `20260926225635` | same-name-different-version | normalized-sql-match |
| `20260926233000_role_dashboard_server_summary.sql` | `20260926232847` | same-name-different-version | normalized-sql-difference |
| `20260927001500_dashboard_role_resolution_production_reconciliation.sql` | `20260927001253` | same-name-different-version | normalized-sql-match |
| `20260927073000_harden_patient_hub_clinical_snapshot_roles.sql` | `20260928124849` | same-name-different-version | normalized-sql-difference |
| `20260928145648_patient_scoped_triage_history.sql` | `20260928145648` | exact-version-and-name | normalized-sql-match |
| `20260928170000_clinical_reference_values.sql` | `20260928171053` | same-name-different-version | normalized-sql-match |

## Differences requiring triage

- `role_dashboard_server_summary`: candidate version `20260926233000`, hosted version `20260926232847`.
- `harden_patient_hub_clinical_snapshot_roles`: candidate version `20260927073000`, hosted version `20260928124849`.

Both pairs have matching migration names but differing normalized bodies. Preserve the candidate and hosted evidence; inspect exact SQL and dependencies before any forward-only remediation.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings, and dollar-quoted bodies. Normalized equality is textual equality only; it does not establish PostgreSQL semantic equivalence or prove which exact source artifact was deployed.

No hosted DDL, migration apply, reset, ledger repair, or historical migration rewrite was performed.
