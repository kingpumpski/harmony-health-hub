# Hosted migration ledger body-comparison tranche 11 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `c665ab9f106e770c35b72a50aa0d535125af1363`
- Candidate file slice: 101–110
- Hosted source: read-only `supabase_migrations.schema_migrations` statement arrays

## Results

| Measure | Count |
|---|---:|
| Candidate files | 10 |
| Pair comparisons | 10 |
| Normalized matches | 7 |
| Normalized differences | 3 |
| Normalization errors | 0 |
| Fetch errors | 0 |

## Pair-level dispositions

| Candidate file | Hosted version | Identity | Body status |
|---|---|---|---|
| `20260929103000_harden_operational_workspace_search_path.sql` | `20260929063050` | same-name-different-version | normalized-sql-match |
| `20260929103000_service_catalogue_department_control.sql` | `20260929063454` | same-name-different-version | normalized-sql-match |
| `20260929110000_insurance_tariff_governance.sql` | `20260929063458` | same-name-different-version | normalized-sql-match |
| `20260929113000_reconcile_billing_canonical_tariffs.sql` | `20260929063506` | same-name-different-version | normalized-sql-match |
| `20260929120000_claim_invoice_reconciliation.sql` | `20260929064521` | same-name-different-version | normalized-sql-difference |
| `20260929121500_claim_reconciliation_read_context.sql` | `20260929063848` | same-name-different-version | normalized-sql-match |
| `20260929150000_canteen_dietary_operational_workspace.sql` | `20260929094721` | same-name-different-version | normalized-sql-difference |
| `20260929150000_patient_canonical_insurer_linkage.sql` | `20260929081044` | same-name-different-version | normalized-sql-difference |
| `20260929150500_seed_patient_meal_menu_permission.sql` | `20260929094922` | same-name-different-version | normalized-sql-match |
| `20260929151000_enable_meal_menu_realtime.sql` | `20260929094950` | same-name-different-version | normalized-sql-match |

## Differences requiring triage

- `claim_invoice_reconciliation`: candidate `20260929120000`, hosted `20260929064521`.
- `canteen_dietary_operational_workspace`: candidate `20260929150000`, hosted `20260929094721`.
- `patient_canonical_insurer_linkage`: candidate `20260929150000`, hosted `20260929081044`.

The latter two share a local timestamp with different migration files; their hosted versions are distinct. Preserve each source independently and review their dependencies and chronology.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings, and dollar-quoted bodies. Normalized equality is textual equality only; it does not establish PostgreSQL semantic equivalence or prove which exact source artifact was deployed.

No hosted DDL, migration apply, reset, ledger repair, or historical migration rewrite was performed.
