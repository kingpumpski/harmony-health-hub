# Hosted migration ledger body-comparison tranche 16 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `a931adca9e7ababf52d8dbc4ef55d495b53c8c10`
- Candidate file slice: 151–160
- Hosted source: read-only live `supabase_migrations.schema_migrations` statement arrays for all ten paired versions

## Results

| Measure | Count |
|---|---:|
| Candidate files | 10 |
| Pair comparisons | 10 |
| Normalized matches | 0 |
| Normalized differences | 10 |
| Normalization errors | 0 |
| Fetch errors | 0 |

## Pair-level results

| Candidate file | Hosted version | Identity | Body status |
|---|---|---|---|
| `20260930170000_repair_start_appointment_encounter_facility_attribution.sql` | `20260930163227` | same-name-different-version | normalized-sql-difference |
| `20260930170100_fix_start_appointment_encounter_btrim.sql` | `20260930163749` | same-name-different-version | normalized-sql-difference |
| `20261001094358_harden_legacy_lineage_and_clinical_rpc_boundaries.sql` | `20261001094358` | same-version-different-name | normalized-sql-difference |
| `20261001095001_harden_encounter_appointment_lab_lineage.sql` | `20261001095001` | same-version-different-name | normalized-sql-difference |
| `20261001095700_harden_acute_clinical_facility_lineage.sql` | `20261001095700` | exact-version-and-name | normalized-sql-difference |
| `20261001100909_harden_legacy_clinical_wrapper_facility_context.sql` | `20261001100909` | exact-version-and-name | normalized-sql-difference |
| `20261001101239_harden_referral_facility_lineage.sql` | `20261001101239` | exact-version-and-name | normalized-sql-difference |
| `20261001101432_repair_radiologist_dashboard_aggregation.sql` | `20261001101432` | exact-version-and-name | normalized-sql-difference |
| `20261001102111_harden_patient_read_facility_context.sql` | `20261001102111` | exact-version-and-name | normalized-sql-difference |
| `20261001102129_harden_admission_and_imaging_facility_context.sql` | `20261001102129` | exact-version-and-name | normalized-sql-difference |

## Priority interpretation

All ten comparisons differ under the repository's conservative SQL normalizer. The set is concentrated on patient/encounter lineage, facility context, referrals, admissions, imaging and radiologist dashboard aggregation.

The two same-version/different-name entries are particularly important:
- `20261001094358` / hosted name `20261001094000_harden_legacy_lineage_and_clinical_rpc_boundaries`.
- `20261001095001` / hosted name `20261001104500_harden_encounter_appointment_lab_lineage`.

The existing source-provenance review already records that the corresponding local bodies differ in SECURITY DEFINER search_path settings and, for one entry, additional facility-exception wording. Keep those differences explicit; a same-version candidate does not establish body identity.

The two same-name/different-version entries for appointment encounter facility attribution and BTRIM correction also require exact source history review. Do not move their timestamps or combine them based only on name.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings and dollar-quoted bodies. Hosted statement arrays are joined with semicolon/newline separators before normalization.

This is textual comparison only. It does not prove PostgreSQL semantic inequivalence, a live vulnerability, or exact deployment provenance. Compare exact hosted and local source, live catalog definitions, ACLs, and downstream migrations before designing any forward repair.

## Safety / disposition

Read-only GitHub source retrieval and read-only hosted ledger queries only. No hosted DDL/DML, migration apply, reset, ledger repair, Auth/Storage change or historical migration rewrite was performed.
