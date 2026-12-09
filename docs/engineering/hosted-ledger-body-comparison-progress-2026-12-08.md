# Hosted migration ledger body-comparison progress — 2026-12-09

## Current scope

- Governance branch: `chore/forward-only-migration-governance`
- Reviewed branch head at this progress update: `fe76b4baf64c4ad6b3eb0b5c36308efd17abb6bf`
- Hosted ledger export: 417 records; read-only live identity check on 2026-12-09 confirmed all 417 version/name pairs still match the repository baseline.
- Active versioned SQL migration files: 712
- Candidate migration files identified with the repository's `normalizeName` rule: 258
- Candidate-to-ledger pairings: 261

The candidate inventory is based on exact version matches and normalized migration-name matches. A candidate may pair with more than one ledger record; hence 261 pairings across 258 files.

## Completed comparison tranches

| Tranche | Candidate file slice | Files fetched | Pair comparisons | Normalized matches | Normalized differences | Fetch errors |
|---|---:|---:|---:|---:|---:|---:|
| 01 | 1–10 | 10 | 12 | 10 | 2 | 0 |
| 02 | 11–20 | 10 | 10 | 7 | 3 | 0 |
| 03 | 21–30 | 10 | 10 | 7 | 3 | 0 |
| 04 | 31–40 | 10 | 10 | 7 | 3 | 0 |
| 05 | 41–50 | 10 | 10 | 3 | 7 | 0 |
| **Total** | **1–50** | **50** | **52** | **34** | **18** | **0** |

Detailed machine-readable and Markdown records:
- `hosted-ledger-body-comparison-tranche-01-2026-12-08.json` / `.md`
- `hosted-ledger-body-comparison-tranche-02-2026-12-08.json` / `.md`
- `hosted-ledger-body-comparison-tranche-03-2026-12-08.json` / `.md`
- `hosted-ledger-body-comparison-tranche-04-2026-12-08.json` / `.md`
- `hosted-ledger-body-comparison-tranche-05-2026-12-09.json` / `.md`

## Comparison method

The comparison follows the repository SQL normalizer approach:
- Normalize CRLF/CR line endings.
- Remove line and nested block comments.
- Collapse whitespace outside quoted tokens.
- Fold ASCII case only in unquoted SQL text.
- Preserve quoted identifiers, string literals, escape-string content, and dollar-quoted bodies.
- Compare the hosted ledger statement array after joining statement strings with semicolon/newline separators.

A normalized match is textual equality under this normalization only. It is not PostgreSQL semantic equivalence, proof of exact historical source identity, or proof that the candidate file was the artifact applied to the hosted database. The uploaded ledger export's capture provenance remains a separate validation requirement.

## Interpretation

The 18 differences found in the first 52 pairings require source-level triage. They must not be resolved by renaming, overwriting, deleting, or reordering historical migrations. Differences may represent substantive SQL changes, statement-export formatting/assembly differences, or competing source histories; each needs a focused review against the exact ledger statements and immutable source provenance.

## Remaining work

- Fetch and compare the remaining 208 candidate files / 209 candidate-to-ledger pairings in bounded tranches.
- Triage all normalized differences by exact source diff, not by filename alone.
- Produce a complete 417-record identity/body status matrix, including ledger rows with no candidate.
- Recover and independently verify the original `20260916002251 / canonical_remote_schema` source; the statement export alone is not accepted as byte-for-byte provenance.
- Reconcile all 21 duplicate timestamp groups without modifying historical migration identities.
- Only after the source/identity gates pass, execute clean bootstrap and upgrade replay in an isolated PostgreSQL 17/Supabase environment.

## Safety / disposition

No migration SQL was changed. No hosted DDL, migration apply, reset, ledger repair, Auth/Storage setting change, extension install, or replay was performed. PR #444 remains draft and not merge-ready.
