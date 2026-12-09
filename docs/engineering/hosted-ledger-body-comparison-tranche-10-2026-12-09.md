# Hosted migration ledger body-comparison tranche 10 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `39628d0bce1eb84b641d528a430b8306068edb73`
- Candidate file slice: 91–100
- Hosted source: read-only `supabase_migrations.schema_migrations` statement arrays

## Results

| Measure | Count |
|---|---:|
| Candidate files | 10 |
| Pair comparisons | 10 |
| Normalized matches | 3 |
| Normalized differences | 7 |
| Normalization errors | 0 |
| Fetch errors | 0 |

## Pair-level dispositions

| Candidate file | Hosted version | Identity | Body status |
|---|---|---|---|
| `20260929070000_ward_bed_facility_boundary.sql` | `20260929055841` | same-name-different-version | normalized-sql-difference |
| `20260929073000_inpatient_facility_boundaries.sql` | `20260929061302` | same-name-different-version | normalized-sql-difference |
| `20260929080000_ward_bed_management_control_plane.sql` | `20260929062036` | same-name-different-version | normalized-sql-difference |
| `20260929081500_ward_management_facility_selection.sql` | `20260929062038` | same-name-different-version | normalized-sql-difference |
| `20260929083000_ward_management_workspace_read_surface.sql` | `20260929062043` | same-name-different-version | normalized-sql-difference |
| `20260929084500_expand_department_service_creation_roles.sql` | `20260929062045` | same-name-different-version | normalized-sql-difference |
| `20260929090000_harden_legacy_ward_visibility.sql` | `20260929062248` | same-name-different-version | normalized-sql-difference |
| `20260929100000_harden_ward_table_data_api_boundary.sql` | `20260929062847` | same-name-different-version | normalized-sql-match |
| `20260929100000_insurance_company_master_data.sql` | `20260929063756` | same-name-different-version | normalized-sql-match |
| `20260929102330_role_dashboard_kpi_semantic_alignment.sql` | `20260929102330` | exact-version-and-name | normalized-sql-match |

## Differences requiring triage

Seven ward/inpatient source pairs differ after normalization:
- `ward_bed_facility_boundary`
- `inpatient_facility_boundaries`
- `ward_bed_management_control_plane`
- `ward_management_facility_selection`
- `ward_management_workspace_read_surface`
- `expand_department_service_creation_roles`
- `harden_legacy_ward_visibility`

These are facility-boundary, ward workspace and role-authorization migrations. Treat them as higher-priority review items because body differences may alter facility isolation, row visibility, or permitted operational actions. Do not infer equivalence from the shared names.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings, and dollar-quoted bodies. Normalized equality is textual equality only; it does not establish PostgreSQL semantic equivalence or prove which exact source artifact was deployed.

No hosted DDL, migration apply, reset, ledger repair, or historical migration rewrite was performed.
