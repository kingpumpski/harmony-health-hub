# Hosted migration ledger body-comparison tranche 07 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `3337dbd58c7c0f2d81e17ef85e1dccd5401e4783`
- Candidate file slice: 61–70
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
| `20260925180000_facility_notification_onboarding.sql` | `20260925150644` | same-name-different-version | normalized-sql-match |
| `20260925192000_notification_advisor_reconciliation.sql` | `20260925161337` | same-name-different-version | normalized-sql-difference |
| `20260925193000_notification_performance_reconciliation.sql` | `20260925161522` | same-name-different-version | normalized-sql-match |
| `20260925194000_notification_facility_policy_finalization.sql` | `20260925161542` | same-name-different-version | normalized-sql-match |
| `20260925200000_notification_advisor_finalization.sql` | `20260925163034` | same-name-different-version | normalized-sql-match |
| `20260925210500_notification_provider_priority_control_plane.sql` | `20260925210500` | exact-version-and-name | normalized-sql-match |
| `20260925233000_add_radiology_technician_role.sql` | `20260925230241` | same-name-different-version | normalized-sql-match |
| `20260925233500_seed_radiology_technician_permissions.sql` | `20260925233744` | same-name-different-version | normalized-sql-match |
| `20260926001056_fix_has_role_policy_execution_boundary.sql` | `20260926001056` | exact-version-and-name | normalized-sql-match |
| `20260926002111_appointment_clinician_rpc_reconciliation.sql` | `20260926002111` | exact-version-and-name | normalized-sql-match |

## Difference requiring triage

- `notification_advisor_reconciliation`: local candidate version `20260925192000`, hosted ledger version `20260925161337`. The normalized bodies differ. Preserve both sources and compare the exact SQL statements before proposing a forward-only correction.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings, and dollar-quoted bodies. Normalized equality is textual equality only; it does not establish PostgreSQL semantic equivalence or prove which exact source artifact was deployed.

No hosted DDL, migration apply, reset, ledger repair, or historical migration rewrite was performed.
