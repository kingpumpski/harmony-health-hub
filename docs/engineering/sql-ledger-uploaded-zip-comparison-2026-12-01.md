# Uploaded local ZIP vs hosted SQL ledger comparison — 2026-12-01

## Evidence

- Hosted SQL ledger report: 417 records, SHA-256 `e59f041cd50da1256d42eee66096141e343dd7fc1bc17efa28b641adcd617a69`.
- User-uploaded project archive: `harmony-health-hub.zip`, SHA-256 `fe5e4075e93e137f15f8c3094055617f33dedd92f4b5119b2d15c7600d7bdefa`.
- ZIP snapshot timestamps: 2026-10-29.
- Uploaded ZIP migration directory: 651 versioned SQL files, 21 duplicate timestamp groups containing 44 files, and one unversioned `$(path)` artifact.
- Latest version in the ZIP: `20261024070000`.

## Results

The comparison independently evaluated timestamp identity, normalized filename identity, and SQL-body candidates. It used the complete 417-record report and all 651 versioned SQL files in the uploaded ZIP.

| Measure | Count |
|---|---:|
| Hosted ledger records | 417 |
| Versioned local SQL files | 651 |
| Exact version + normalized filename identity | 68 |
| Same version, different filename suffix | 10 |
| Same filename suffix, different version | 182 |
| Neither same-version nor same-name candidate | 157 |
| Exact identity and tokenized SQL-body match | 43 |
| Exact identity but tokenized SQL body differs | 25 |
| Same version / different filename: body match | 3 |
| Same version / different filename: body differs | 7 |
| Same name / different version: body match | 144 |
| Same name / different version: body differs | 38 |
| No version or name candidate | 157 |
| Any filename candidate with a tokenized SQL-body match | 190 |
| Candidate files present but no tokenized body match | 70 |

The 70 candidate-bearing records without a token match break down into 25 exact-identity differences, 7 same-version/different-name differences, and 38 same-name/different-version differences. Across the 417 ledger records, 190 have at least one candidate SQL body match, including 3 same-version/different-name matches and 144 same-name/different-version matches. Those are useful recovery leads, not proof of original deployment provenance.

## Comparison method and limitations

SQL line and nested block comments were removed; SQL was tokenized with longest-match operators; unquoted words were case-folded; single-quoted strings and double-quoted identifiers were preserved. A separate conservative comment/whitespace comparison is also retained in the generated JSON/CSV evidence.

This is a lightweight lexical comparison, not a PostgreSQL parser, semantic-equivalence proof, or proof of the exact SQL bytes originally applied to the hosted database. Complex SQL and dynamic SQL require manual review. The ZIP is an older local snapshot, not current GitHub `main` or the governance branch. The numbers must not be substituted for a fresh checkout comparison.

## Required follow-up

1. Repeat this comparison against current `main` and the migration-governance branch.
2. Manually review the 25 exact-identity/body-difference cases and 10 same-version/different-name cases.
3. Investigate the 182 same-name/different-version and 157 no-candidate entries using Git history, source provenance, and deployed definitions.
4. Keep all 21 duplicate timestamp groups fail-closed. The clinical schema/RLS collision, service-order state-model collision, and ACL review remain independent blockers.
5. Keep the September canonical schema snapshot as an isolated bootstrap candidate; do not insert it into the active migration sequence before resolving chronology and managed Supabase dependencies.
6. Validate fresh bootstrap and existing-install forward upgrade separately on disposable PostgreSQL.

## Safety

No active migration file was changed or executed by this comparison. No hosted database DDL/DML, migration-ledger update, reset, or Supabase configuration change was performed.

## Current GitHub source verification (2026-12-01)

The 25 exact-version-and-name candidates whose uploaded-ZIP bodies differed from the hosted ledger were checked again against current GitHub `main`:

- All 25 current `main` SQL files were fetched and token-compared against the corresponding hosted ledger SQL statements.
- Tokenized SQL-body matches: **0 of 25**.
- Git blob SHA values for these 25 files are identical between current `main` and this governance branch: **25 of 25**.
- The uploaded ZIP's Git blob SHA values differ from current `main` for these same 25 files: **25 of 25**.

This confirms that the 25 body discrepancies are not merely caused by the uploaded ZIP being an older checkout; the current repository files on both branches still differ from the SQL recorded in the hosted ledger report. Examples include patient-hub clinical snapshot access, inpatient transfer facility guards, report-policy authorization helpers, and radiologist dashboard aggregation. These are source differences requiring individual review, not proof that the hosted database is wrong or that the repository file should be overwritten.

The remaining 43 exact-identity candidates that token-matched the uploaded ZIP have not yet all been revalidated against current GitHub file contents. The 10 same-version/different-name and 182 same-name/different-version groups also remain subject to source-level verification.
