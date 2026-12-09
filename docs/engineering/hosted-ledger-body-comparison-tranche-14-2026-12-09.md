# Hosted migration ledger body-comparison tranche 14 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `eae25e81b176cf1c4f2527b01c5391e42cb09c1f`
- Candidate file slice: 131–140
- Hosted source: read-only live `supabase_migrations.schema_migrations` statement arrays for all ten paired versions
- Hosted project: `harmony-health-hub`; project status `ACTIVE_HEALTHY`; PostgreSQL 17

## Results

| Measure | Count |
|---|---:|
| Candidate files | 10 |
| Pair comparisons | 10 |
| Normalized matches | 3 |
| Normalized differences | 7 |
| Normalization errors | 0 |
| Fetch errors | 0 |

## Pair-level results

| Candidate file | Hosted version | Identity | Body status |
|---|---|---|---|
| `20260929234000_scope_reports_to_role_audiences.sql` | `20260929235742` | same-name-different-version | normalized-sql-match |
| `20260929238000_seed_departmental_reporting_catalogue.sql` | `20260930000158` | same-name-different-version | normalized-sql-match |
| `20260930001351_atomic_account_profile_save_audit.sql` | `20260930001351` | exact-version-and-name | normalized-sql-difference |
| `20260930001902_structured_lab_parameter_result_workflow.sql` | `20260930001902` | exact-version-and-name | normalized-sql-difference |
| `20260930012000_harden_department_queue_multirole.sql` | `20260930011120` | same-name-different-version | normalized-sql-difference |
| `20260930012647_canonical_clinical_facility_reconciliation_control_plane.sql` | `20260930012647` | exact-version-and-name | normalized-sql-difference |
| `20260930013529_remove_abandoned_clinical_facility_reconciliation.sql` | `20260930013529` | exact-version-and-name | normalized-sql-difference |
| `20260930017000_complete_remaining_facility_attribution.sql` | `20260930014945` | same-name-different-version | normalized-sql-difference |
| `20260930017200_harden_facility_reconciliation_audit.sql` | `20260930101956` | same-name-different-version | normalized-sql-difference |
| `20260930104743_system_superuser_role.sql` | `20260930104743` | exact-version-and-name | normalized-sql-match |

## Differences requiring source-level triage

The seven differences are:
- `atomic_account_profile_save_audit` — exact version/name identity, differing SQL body.
- `structured_lab_parameter_result_workflow` — exact version/name identity, differing SQL body.
- `harden_department_queue_multirole` — same-name/different-version identity, differing SQL body.
- `canonical_clinical_facility_reconciliation_control_plane` — exact version/name identity, differing SQL body.
- `remove_abandoned_clinical_facility_reconciliation` — exact version/name identity, differing SQL body.
- `complete_remaining_facility_attribution` — same-name/different-version identity, differing SQL body.
- `harden_facility_reconciliation_audit` — same-name/different-version identity, differing SQL body.

Prioritize the facility-reconciliation cluster for exact statement-level review because it affects facility attribution, clinical record ownership and audit history. Review the laboratory and department queue differences for authorization, role, and facility-scope changes. Do not infer semantics from names or assume a same-version/name candidate is the deployed body.

## Matches

Three candidates are normalized SQL-body matches:
- `scope_reports_to_role_audiences`
- `seed_departmental_reporting_catalogue`
- `system_superuser_role`

Two are same-name/different-version candidates; the system-superuser candidate is an exact version/name candidate. These are normalized body matches only, not historical execution provenance.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings and dollar-quoted bodies. Hosted statement arrays are joined with semicolon/newline separators before normalization.

A normalized match is not PostgreSQL semantic equivalence or proof that the repository file was the exact artifact applied. A normalized difference requires focused source review; it does not by itself establish a live defect.

## Safety / disposition

This tranche used read-only GitHub source retrieval and read-only hosted migration-ledger queries. No migration SQL was changed or applied. No hosted DDL/DML, reset, ledger repair, Auth/Storage setting change or production replay was performed. Historical source identities remain untouched.
