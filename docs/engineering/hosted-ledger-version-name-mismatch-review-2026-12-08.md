# Hosted ledger version/name mismatch review — 2026-12-08

## Scope

A read-only source comparison was performed for all ten hosted ledger entries previously classified as a version-present/name-mismatch. Each hosted row's recorded `statements` array was compared with the local SQL file at the same 14-digit version using the repository's SQL normalization approach: line endings normalized, comments removed, unquoted SQL ASCII case folded, whitespace collapsed, and quoted strings, identifiers and dollar-quoted bodies preserved.

The hosted statement-array SHA-256 values below are calculated over `array_to_string(statements, E'\\n\\n')`. They identify the exact hosted ledger source used in the comparison.

## Results

| Hosted version | Hosted ledger name | Local same-version file | Result |
|---|---|---|---|
| `20260918163330` | `add_remaining_runtime_fk_indexes_20260918` | `20260918163330_add_remaining_runtime_fk_indexes.sql` | Exact normalized SQL body match |
| `20261001094358` | `20261001094000_harden_legacy_lineage_and_clinical_rpc_boundaries` | `20261001094358_harden_legacy_lineage_and_clinical_rpc_boundaries.sql` | SQL body differs; SECURITY DEFINER search_path settings differ across function definitions |
| `20261001095001` | `20261001104500_harden_encounter_appointment_lab_lineage` | `20261001095001_harden_encounter_appointment_lab_lineage.sql` | SQL body differs only in SECURITY DEFINER search_path settings in the reviewed normalized comparison |
| `20261001151540` | `20261001173000_harden_outside_lab_document_facility_context` | `20261001151540_harden_outside_lab_document_facility_context.sql` | SQL body differs only in SECURITY DEFINER search_path setting in the reviewed normalized comparison |
| `20261001151542` | `20261001173100_harden_insurance_claim_facility_context` | `20261001151542_harden_insurance_claim_facility_context.sql` | SQL body differs in SECURITY DEFINER search_path and invoice-facility exception wording |
| `20261001152336` | `20261001152000_harden_service_order_trigger_execute_boundary` | `20261001152336_harden_service_order_trigger_execute_boundary.sql` | Exact normalized SQL body match |
| `20261001152358` | `20261001152100_lock_internal_trigger_function_execute_grants` | `20261001152358_lock_internal_trigger_function_execute_grants.sql` | Exact normalized SQL body match |
| `20261001152608` | `20261001154500_harden_pharmacy_care_transition_document_boundaries` | `20261001152608_harden_pharmacy_care_transition_document_boundaries.sql` | SQL body differs only in SECURITY DEFINER search_path setting in the reviewed normalized comparison |
| `20261001152610` | `20261001160000_harden_pharmacy_pos_facility_context` | `20261001152610_harden_pharmacy_pos_facility_context.sql` | SQL body differs only in SECURITY DEFINER search_path setting in the reviewed normalized comparison |
| `20261001152932` | `20261001101500_harden_authenticated_clinical_mutation_boundaries` | `20261001152932_harden_authenticated_clinical_mutation_boundaries.sql` | SQL body differs only in SECURITY DEFINER search_path setting in the reviewed normalized comparison |

Summary: 3 of 10 entries have exact normalized SQL body matches; 7 have body differences. Five of those seven match after masking only the search_path clauses. The other two also show additional differences: one has a further function search_path form, and one has a different invoice-facility exception message.

## Hosted source fingerprints

| Version | Statements | SQL characters | Hosted statement-array SHA-256 |
|---|---:|---:|---|
| `20260918163330` | 1 | 1,884 | `91b1f04cfbde19a3deeb66eea5a9ec4cfa7c893dadccd1d8b70f2f80b8c17d47` |
| `20261001094358` | 1 | 36,657 | `14d5ed18961893879358b700e4e972c6ef048c0e986126c79d4507428c71b462` |
| `20261001095001` | 1 | 20,328 | `e43d55429cb508b6ec400eab60f6d3bec0684143a84f591ef15fb062b14e244e` |
| `20261001151540` | 1 | 4,521 | `8bce5fab9b564599f781b99d05da0ed2ef057594cf5b5b5b6790f9b52fa4d222` |
| `20261001151542` | 1 | 3,291 | `bbdd350dab1fc7c924c8ab4b0661c7b1fe3efa684f8ac808c2aeef7747b2f33b` |
| `20261001152336` | 1 | 571 | `de3be9f2805cedc77e4f28b00c84ab23a1fd01b3aa7c138874c5c90745d0f3f5` |
| `20261001152358` | 1 | 3,265 | `7d6136f05310ac572b7996a942356ee6db056eb409202ac714970999f47bf0bc` |
| `20261001152608` | 1 | 10,716 | `05ef63a84c4d59a5cd85704a6ba89869edc53c05d39b93d014b45e868d042724` |
| `20261001152610` | 1 | 4,712 | `c1287bbc62ec179b8344011f1426767cfd851afe40649c0281708bf46d0a2f83` |
| `20261001152932` | 1 | 18,982 | `679b4911b107f19503c16b130225ae77c0876a3b81eece1cfd0da6c1122e68d5` |

## Interpretation

The exact-body matches establish that three version/name differences are naming metadata drift, not SQL body drift under the stated normalization method. The other seven must not be treated as equivalent based on filename or broad functional similarity. `search_path` is security-relevant for SECURITY DEFINER functions; a local empty search_path and a hosted `pg_catalog, public` path are not interchangeable provenance records. The invoice-facility exception wording is a further source-level difference that should be retained in the evidence.

The hosted name often embeds a different local timestamp-like prefix. That is evidence of a naming discrepancy, not permission to rename, renumber, edit the hosted ledger, or replace historical source files.

## Required next actions

1. Preserve the hosted statement-array fingerprints and local file identities.
2. For the seven body-different entries, review each SECURITY DEFINER function's exact live definition, ACL and authorization semantics; do not assume the local empty search_path candidate is what was deployed.
3. Resolve the two non-path differences through exact SQL source and deployed catalog evidence.
4. Keep the three exact-body matches classified as source-body matches only; hosted execution provenance and clean replay are separate gates.
5. Continue to block clean replay while the 21 duplicate-version groups remain unresolved.

No hosted data, schema, functions, grants, migration ledger, or repository historical migration files were changed by this review.

## Archived hosted SQL for the seven body-different cases

The hosted SQL statement arrays for all seven body-different cases are preserved under `docs/engineering/recovered-sql-ledger/`, with source-array and recovered-file hashes in its manifest. This makes the exact historical bodies available for review alongside their local same-version candidates. The three exact normalized-body matches are not duplicated in the evidence directory.

A difference limited to `search_path` is still a material SECURITY DEFINER source difference. Do not treat the seven files as equivalent, replace local files, or promote the recovered versions into the active migration chain. The expanded hash/byte-length evidence is enforced by `test:migration-ledger-source-reconciliation`.
