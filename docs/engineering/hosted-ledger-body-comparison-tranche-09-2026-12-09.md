# Hosted migration ledger body-comparison tranche 09 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `cd51946a6d92768a0bfa00cc334ed405498060e3`
- Candidate file slice: 81–90
- Hosted source: read-only `supabase_migrations.schema_migrations` statement arrays

## Results

| Measure | Count |
|---|---:|
| Candidate files | 10 |
| Pair comparisons | 10 |
| Normalized matches | 5 |
| Normalized differences | 5 |
| Normalization errors | 0 |
| Fetch errors | 0 |

## Pair-level dispositions

| Candidate file | Hosted version | Identity | Body status |
|---|---|---|---|
| `20260928171200_harden_clinical_reference_audit_trigger.sql` | `20260928171108` | same-name-different-version | normalized-sql-match |
| `20260928183000_complete_triage_clinical_reference_coverage.sql` | `20260928172610` | same-name-different-version | normalized-sql-difference |
| `20260928185147_clinical_operations_lifecycle_role_parity.sql` | `20260928185147` | exact-version-and-name | normalized-sql-match |
| `20260928210000_add_bmi_clinical_reference.sql` | `20260928220742` | same-name-different-version | normalized-sql-match |
| `20260928220815_harden_triage_priority_authority.sql` | `20260928220815` | exact-version-and-name | normalized-sql-difference |
| `20260928224825_harden_triage_table_data_api_boundary.sql` | `20260928224825` | exact-version-and-name | normalized-sql-match |
| `20260928233000_triage_offline_idempotency.sql` | `20260928234353` | same-name-different-version | normalized-sql-difference |
| `20260928234414_harden_triage_offline_execute_boundary.sql` | `20260928234414` | exact-version-and-name | normalized-sql-difference |
| `20260929060000_triage_server_vital_requirement_parity.sql` | `20260929055007` | same-name-different-version | normalized-sql-match |
| `20260929062000_triage_offline_replay_race_safety.sql` | `20260929055513` | same-name-different-version | normalized-sql-difference |

## Differences requiring triage

- `complete_triage_clinical_reference_coverage`: candidate `20260928183000`, hosted `20260928172610`.
- `harden_triage_priority_authority`: candidate and hosted version `20260928220815`.
- `triage_offline_idempotency`: candidate `20260928233000`, hosted `20260928234353`.
- `harden_triage_offline_execute_boundary`: candidate and hosted version `20260928234414`.
- `triage_offline_replay_race_safety`: candidate `20260929062000`, hosted `20260929055513`.

Preserve both sources. Differences must be reviewed for behavioral changes, authorization boundary changes, replay/idempotency semantics and dependency ordering before any forward-only repair is proposed.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings, and dollar-quoted bodies. Normalized equality is textual equality only; it does not establish PostgreSQL semantic equivalence or prove which exact source artifact was deployed.

No hosted DDL, migration apply, reset, ledger repair, or historical migration rewrite was performed.
