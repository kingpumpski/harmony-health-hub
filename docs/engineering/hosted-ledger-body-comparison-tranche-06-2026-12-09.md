# Hosted migration ledger body-comparison tranche 06 — 2026-12-09

- Governance branch: `chore/forward-only-migration-governance`
- Source branch head at comparison: `a14349d6353e86e27ad2d663ddb0b6987ba65b17`
- Candidate file slice: 51–60
- Hosted source: read-only `supabase_migrations.schema_migrations` statement arrays

## Results

| Measure | Count |
|---|---:|
| Candidate files | 10 |
| Pair comparisons | 10 |
| Normalized matches | 3 |
| Normalized differences | 6 |
| Normalization errors | 1 |
| Fetch errors | 0 |

## Pair-level dispositions

| Candidate file | Hosted version | Identity | Body status |
|---|---|---|---|
| `20260921121000_post_merge_runtime_role_lookup_fix.sql` | `20260921064730` | same-name-different-version | normalized-sql-difference |
| `20260922090000_operational_workspace_medication_read_minimization.sql` | `20260922083045` | same-name-different-version | normalized-sql-match |
| `20260924232338_inpatient_transfer_movement_integrity.sql` | `20260924232338` | exact-version-and-name | normalization-error |
| `20260925092107_grant_report_access_policy_functions.sql` | `20260925092107` | exact-version-and-name | normalized-sql-match |
| `20260925092128_scope_report_policy_authorization_helpers.sql` | `20260925092128` | exact-version-and-name | normalized-sql-difference |
| `20260925093526_scope_report_generation_run_rbac.sql` | `20260925093526` | exact-version-and-name | normalized-sql-match |
| `20260925115745_encounter_lifecycle_amendments.sql` | `20260925115745` | exact-version-and-name | normalized-sql-difference |
| `20260925134409_clinical_encounter_continuity_configuration.sql` | `20260925134409` | exact-version-and-name | normalized-sql-difference |
| `20260925141721_harden_clinical_order_linkage_and_result_notifications.sql` | `20260925141721` | exact-version-and-name | normalized-sql-difference |
| `20260925145941_lab_result_attention_deeplink.sql` | `20260925145941` | exact-version-and-name | normalized-sql-difference |

## Important source defect

The local `20260924232338_inpatient_transfer_movement_integrity.sql` file contains a malformed dollar-quote opener, `AS $`, in the `create_patient_admission` function, followed by `$$;`. The hosted ledger copy has the valid `AS $$` opener and matching `$$;` closer. The local file therefore cannot be normalized and must not be treated as a match. The historical migration was not modified; the discrepancy is retained as evidence for forward-only remediation and bootstrap review.

## Method and limitations

The comparison normalizes line endings, removes line and nested block comments, collapses whitespace outside quoted tokens, folds ASCII case only outside quoted content, and preserves quoted identifiers, string literals, escape strings, and dollar-quoted bodies. Normalized equality is textual equality only; it does not establish PostgreSQL semantic equivalence or prove which exact source artifact was deployed.

No hosted DDL, migration apply, reset, ledger repair, or historical migration rewrite was performed.
