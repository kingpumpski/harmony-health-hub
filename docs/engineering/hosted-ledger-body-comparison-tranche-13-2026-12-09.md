# Hosted migration ledger body-comparison tranche 13 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `f2344f8afb626c122c544240e5aa646bc0900e4e`
- Candidate file slice: 121–130
- Hosted source: read-only `supabase_migrations.schema_migrations` statement arrays

## Results

| Measure | Count |
|---|---:|
| Candidate files | 10 |
| Pair comparisons | 10 |
| Normalized matches | 9 |
| Normalized differences | 1 |
| Normalization errors | 0 |
| Fetch errors | 0 |

## Pair-level dispositions

| Candidate file | Hosted version | Identity | Body status |
|---|---|---|---|
| `20260929184500_harden_security_definer_auth_helper_paths_batch5.sql` | `20260929142353` | same-name-different-version | normalized-sql-match |
| `20260929190000_role_dashboard_radiologist_workflow_boundary.sql` | `20260929101220` | same-name-different-version | normalized-sql-match |
| `20260929200000_fix_canteen_menu_rbac_realtime.sql` | `20260929143037` | same-name-different-version | normalized-sql-difference |
| `20260929200000_role_dashboard_kpi_cleanup.sql` | `20260929141826` | same-name-different-version | normalized-sql-match |
| `20260929203000_active_dashboard_role_context.sql` | `20260929142436` | same-name-different-version | normalized-sql-match |
| `20260929203000_harden_security_definer_read_workspace_paths_batch6.sql` | `20260929143830` | same-name-different-version | normalized-sql-match |
| `20260929204500_harden_security_definer_clinical_context_paths_batch7.sql` | `20260929144302` | same-name-different-version | normalized-sql-match |
| `20260929233000_account_reporting_lab_document_foundations.sql` | `20260929235557` | same-name-different-version | normalized-sql-match |
| `20260929234000_scope_reports_to_role_audiences.sql` | `20260929235742` | same-name-different-version | normalized-sql-match |
| `20260929238000_seed_departmental_reporting_catalogue.sql` | `20260930000158` | same-name-different-version | normalized-sql-match |

## Difference requiring triage

- `fix_canteen_menu_rbac_realtime`: candidate `20260929200000`, hosted `20260929143037`. The migration name matches but the normalized bodies differ. Review topic authorization, role/facility conditions and subsequent realtime policy migrations before proposing any repair.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings, and dollar-quoted bodies. Normalized equality is textual equality only; it does not establish PostgreSQL semantic equivalence or prove which exact source artifact was deployed.

No hosted DDL, migration apply, reset, ledger repair, or historical migration rewrite was performed.
