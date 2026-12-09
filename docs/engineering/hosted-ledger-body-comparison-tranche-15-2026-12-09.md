# Hosted migration ledger body-comparison tranche 15 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `b833720edad26c161c43b555570b1b1c088dbaec`
- Candidate file slice: 141–150
- Hosted source: read-only live `supabase_migrations.schema_migrations` statement arrays for all ten paired versions

## Results

| Measure | Count |
|---|---:|
| Candidate files | 10 |
| Pair comparisons | 10 |
| Normalized matches | 2 |
| Normalized differences | 8 |
| Normalization errors | 0 |
| Fetch errors | 0 |

## Pair-level results

| Candidate file | Hosted version | Identity | Body status |
|---|---|---|---|
| `20260930104819_facility_identity_and_cross_facility_governance.sql` | `20260930104819` | exact-version-and-name | normalized-sql-difference |
| `20260930105125_enforce_facility_owned_record_read_boundaries.sql` | `20260930105125` | exact-version-and-name | normalized-sql-difference |
| `20260930105412_lock_facility_context_switching.sql` | `20260930105412` | exact-version-and-name | normalized-sql-match |
| `20260930105508_derive_single_facility_context_for_users.sql` | `20260930105425` | same-name-different-version | normalized-sql-difference |
| `20260930123719_fix_medication_administration_inventory_schema_mismatch.sql` | `20260930123719` | exact-version-and-name | normalized-sql-difference |
| `20260930123830_automate_medication_frequency_scheduling.sql` | `20260930123830` | exact-version-and-name | normalized-sql-difference |
| `20260930123849_current_patient_treatment_context.sql` | `20260930123849` | exact-version-and-name | normalized-sql-difference |
| `20260930135600_expand_current_treatment_admin_access.sql` | `20260930144000` | same-name-different-version | normalized-sql-match |
| `20260930152000_durable_medication_alert_acknowledgement.sql` | `20260930160347` | same-name-different-version | normalized-sql-difference |
| `20260930163000_harden_medication_alert_acknowledgement.sql` | `20260930161253` | same-name-different-version | normalized-sql-difference |

## Difference triage priorities

Eight normalized SQL-body differences require exact source review:
- Facility identity and cross-facility governance.
- Facility-owned record read boundaries.
- Single-facility context derivation (same-name/different-version).
- Medication-administration inventory schema compatibility.
- Medication frequency scheduling.
- Current patient treatment context.
- Durable medication alert acknowledgement (same-name/different-version).
- Medication alert acknowledgement hardening (same-name/different-version).

These are high-impact authorization, facility-isolation and medication-workflow areas. Compare exact hosted statements with the local SQL and the final live catalog before proposing any corrective migration. A name match or an apparently similar function is not a substitute for body provenance.

## Matches

- `lock_facility_context_switching` — exact version/name candidate.
- `expand_current_treatment_admin_access` — same-name/different-version candidate.

Normalized body equality is not proof that the file was the artifact originally applied.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings and dollar-quoted bodies. Hosted statement arrays are joined with semicolon/newline separators before normalization.

This is textual comparison, not PostgreSQL semantic equivalence, authorization approval, or proof of execution provenance.

## Safety / disposition

Read-only GitHub source retrieval and read-only hosted ledger queries only. No hosted DDL/DML, migration apply, reset, ledger repair, Auth/Storage change or historical migration rewrite was performed.
