# Hosted SQL ledger candidate inventory against governance branch — 2026-12-01

## Inputs and scope

- Hosted ledger metadata snapshot: `supabase/migration-ledger-baseline.json`.
- Ledger project ref: `ygqoptvezotdqhtimdkr`.
- Snapshot captured: `2026-11-23`.
- Hosted ledger records: 417 unique versions, from `20260916002251` through `20261026141054`.
- Governance branch: `chore/forward-only-migration-governance`.
- Recursive Git tree retrieval was complete (`truncated=false`).
- Scope: versioned SQL files under `supabase/migrations/`.

## Governance branch inventory

| Measure | Count |
|---|---:|
| Versioned SQL migration files | 674 |
| Unique filename timestamp versions | 651 |
| Duplicate timestamp groups | 21 |
| Additional files beyond one per unique timestamp | 23 |
| Exact version + normalized filename candidates | 68 |
| Hosted versions with any same-version candidate | 78 |
| Same-version candidates with a different normalized filename | 10 |
| Hosted versions absent by version | 339 |
| Absent versions with at least one same-name candidate | 182 |
| Absent versions with no same-name candidate | 157 |
| Distinct repository files in union of same-version and same-name candidate sets | 258 |

## Interpretation

This is a filename-candidate inventory only. The counts do not establish that a candidate's SQL body matches the hosted ledger statement array, that it is the exact source originally applied, or that the repository can be replayed safely.

The 258 candidate files are the bounded source set for the next normalized SQL-body comparison. A same-name candidate under a different timestamp is not evidence of historical identity. A same-version candidate with a different suffix is likewise not an identity match.

The 21 duplicate timestamp groups remain independent ordering/identity blockers. Two groups contain three files each, accounting for 23 extra files beyond one file per timestamp. The branch also retains the cross-branch `20261201090000` collision documented separately: main and governance branch contain different clinical changes at the same timestamp.

## Important exclusions

- The archived uploaded ledger report is a separate 417-record artifact containing SQL statement arrays. This inventory uses the repository's captured metadata baseline only.
- No normalized SQL-body comparison is claimed here.
- No historical migration file was renamed, deleted, merged or renumbered.
- No canonical baseline was placed in the active migration directory.
- No hosted database, schema, or migration ledger was changed.

## Next validation steps

1. Run `scripts/compare-sql-ledger-sources.mjs` against the exact uploaded 417-record statement report and a full checkout of this branch.
2. Review every same-version/different-name candidate and every body mismatch individually.
3. Recover absent source files from Git history and deployment artifacts; clearly distinguish original source from reconstructed SQL.
4. Resolve duplicate timestamp groups only with provenance and replay evidence.
5. Validate clean bootstrap and existing-install upgrade paths in disposable PostgreSQL environments before changing active migration ordering or identities.
