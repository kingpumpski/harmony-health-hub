# Hosted SQL ledger candidate inventory against current main — 2026-12-01

## Inputs

- Hosted SQL ledger report: 417 records, 417 unique versions, captured report SHA-256 `e59f041cd50da1256d42eee66096141e343dd7fc1bc17efa28b641adcd617a69`.
- GitHub repository tree: `main`, recursive tree snapshot retrieved 2026-12-01.
- Scope: versioned `supabase/migrations/*.sql` files only.

## Current filename-candidate inventory

| Measure | Count |
|---|---:|
| Current main versioned SQL migration files | 653 |
| Hosted ledger records | 417 |
| Exact version + normalized filename candidates | 68 |
| Hosted versions with any same-version candidate | 78 |
| Same-version candidates with a different normalized filename | 10 |
| Hosted versions absent from main by version | 339 |
| Absent versions with at least one same-name candidate | 182 |
| Absent versions with no same-name candidate | 157 |
| Distinct repository files in the union of same-version and same-name candidate sets | 258 |

## Interpretation

This updates the older filename-only inventory with the current `main` tree. The 258 candidate files are the bounded set for the next SQL-body comparison pass. A same-name candidate at another version is not evidence of the exact SQL applied, and a same-version candidate with a different suffix is not an identity match.

The counts are not a SQL-body comparison. They do not confirm whether any candidate body matches the hosted ledger's statement array. The earlier uploaded-ZIP lexical comparison found 190 body matches, but the ZIP is an older 2026-10-29 snapshot and those results must not be transferred to current `main` without re-running the normalized SQL comparison against the current file contents.

## Next work

1. Compare normalized SQL bodies for all 258 current-main candidate files against the 417 hosted ledger records using the repository's SQL normalizer.
2. Record exact body matches separately from exact filename identities.
3. Review every body-different candidate, especially same-version and same-name candidates.
4. Recover no-candidate sources through Git history, deployment artifacts and source provenance; do not synthesize replacements from current database definitions without clearly marking them as reconstruction.
5. Repeat the inventory against the governance branch and keep the cross-branch `20261201090000` collision as a separate blocker.

## Safety

This inventory reads repository tree metadata and the hosted-ledger report only. It does not change migrations, execute SQL, or modify any database or hosted migration ledger.
