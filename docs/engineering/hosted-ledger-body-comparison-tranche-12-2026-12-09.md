# Hosted migration ledger body-comparison tranche 12 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `bc5f491495cfb860c2aacc1c01e32ffee50de66e`
- Candidate file slice: 111–120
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
| `20260929151500_fix_canteen_realtime_topic_authorization.sql` | `20260929095050` | same-name-different-version | normalized-sql-match |
| `20260929152000_restrict_canteen_patient_context_fields.sql` | `20260929095149` | same-name-different-version | normalized-sql-match |
| `20260929163000_cover_unindexed_foreign_keys.sql` | `20260929095154` | same-name-different-version | normalized-sql-match |
| `20260929164500_harden_claim_security_definer_search_path.sql` | `20260929095507` | same-name-different-version | normalized-sql-match |
| `20260929170000_role_dashboard_workflow_kpi_alignment.sql` | `20260929100626` | same-name-different-version | normalized-sql-difference |
| `20260929171500_harden_clinical_security_definer_search_paths.sql` | `20260929100439` | same-name-different-version | normalized-sql-match |
| `20260929174500_patient_workflow_field_authorization.sql` | `20260929100746` | same-name-different-version | normalized-sql-difference |
| `20260929180000_harden_clinical_financial_security_definer_search_paths_batch2.sql` | `20260929101100` | same-name-different-version | normalized-sql-match |
| `20260929181500_harden_security_definer_workflow_paths_batch3.sql` | `20260929141913` | same-name-different-version | normalized-sql-match |
| `20260929183000_harden_security_definer_workflow_paths_batch4.sql` | `20260929142135` | same-name-different-version | normalized-sql-match |

## Differences requiring triage

- `role_dashboard_workflow_kpi_alignment`: candidate `20260929170000`, hosted `20260929100626`.
- `patient_workflow_field_authorization`: candidate `20260929174500`, hosted `20260929100746`.

Both are same-name/different-version pairings. Review their exact role semantics, patient-field access rules, callers and subsequent hardening migrations before treating the candidate and hosted bodies as interchangeable.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings, and dollar-quoted bodies. Normalized equality is textual equality only; it does not establish PostgreSQL semantic equivalence or prove which exact source artifact was deployed.

No hosted DDL, migration apply, reset, ledger repair, or historical migration rewrite was performed.
