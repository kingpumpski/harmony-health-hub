# Hosted migration ledger to repository source reconciliation — 2026-11-27

## Snapshot

Read-only comparison of the saved 417-entry hosted ledger baseline for project `ygqoptvezotdqhtimdkr` against the repository `supabase/migrations` directory snapshot at commit `ad2cfecf44b88b3b92f7ebdfe46f288bf09e8011` (latest migration version `20261127104000`). The 666-file count is the immutable source-snapshot scope, not a cap on later forward-only additions.

| Measure | Count |
|---|---:|
| Active repository migration files | 666 |
| Hosted ledger entries | 417 |
| Exact version + name source filename present | 68 |
| Version present but filename name differs | 10 |
| Hosted ledger versions absent from active directory | 339 |
| Absent versions with same-name file under another version | 182 |
| Absent versions with no same-name candidate | 157 |
| Duplicate local version groups | 21 (44 files) |

The machine-readable per-entry inventory is `migration-ledger-source-reconciliation-2026-11-27.json`. It records the exact Git blob SHA for each same-version file and same-name candidate. A CI contract verifies the snapshot against the active directory and saved ledger.

## Interpretation

The 417 hosted migration identities are internally consistent with the saved ledger baseline, but that does **not** mean the 417 original SQL bodies are present in the active repository.

- Only 68 ledger entries have an active SQL filename matching both the exact hosted version and name.
- Ten ledger versions exist locally but their filename suffix differs from the recorded hosted name.
- 339 hosted versions have no active file with that version. Of these, 182 have a file with the same name under another version; this is a candidate mapping only, not proof of byte-identical SQL or historical deployment.
- 157 hosted entries have neither an exact version file nor a same-name file candidate in the active migration directory.
- The ledger stores version/name identities only. It contains no SQL body or checksum, so it cannot prove that a same-name candidate is the original applied source.

This is a broader migration-provenance blocker than duplicate filenames alone. A clean replay of the 666-file snapshot cannot be treated as a replay of the 417-entry hosted history. The missing `20260916002251_canonical_remote_schema.sql` remains the most important baseline gap.

## Required resolution

1. Preserve this inventory and all source files; do not bulk-rename candidates to match ledger versions.
2. Recover original SQL from Git history, archived project exports, prior development environment backups, release artifacts, or backups where provenance can be verified.
3. For each same-name candidate, compare full SQL semantics and exact object effects against trusted release artifacts or database catalog evidence. A filename match is not enough.
4. Recover a complete schema-only export from the approved authoritative database as a separate new-environment bootstrap, with checksums and a clear exclusion policy for patient data, Auth users, storage objects, secrets and credentials.
5. Validate existing-environment upgrades independently from new-environment bootstrap. Do not fabricate historical SQL, backdate a baseline, or edit the hosted migration ledger to force parity.
6. Keep clean replay blocked until the historical source gap, the duplicate groups, and the canonical bootstrap path have explicit dispositions and disposable PostgreSQL 17 validation.

## CI contract

`scripts/migration-ledger-source-reconciliation-contract.mjs` verifies every ledger entry, local source status, candidate path and Git blob SHA against the captured inventory. It intentionally does not promote candidate files to authoritative migration sources or mark the migration history resolved.

No database writes, migration application, reset, or branch creation occurred during this audit.


## CI validation

On commit `cd526b314459a43ed4c39837de35e4a71f28757c`, the new source-reconciliation contract passed in the Migration contract workflow and printed: 68 exact source identities, 10 same-version/name mismatches, 339 absent hosted versions. It verified all candidate file Git blob SHAs against the repository snapshot and did not promote candidates to authoritative sources.

Quality workflow [#46023170576](https://github.com/kingpumpski/harmony-health-hub/actions/runs/46023170576) passed. Migration contract workflow [#46023170630](https://github.com/kingpumpski/harmony-health-hub/actions/runs/46023170630) passed the full migration-parity source contracts, then failed at the existing duplicate migration identity preflight. PostgreSQL startup and clean replay were skipped.


## Forward-only inventory handling (2026-12-01)

The source reconciliation contract now distinguishes the captured 666-file inventory (through version `20261127104000`) from migrations added strictly after that snapshot. New forward-only migrations are allowed and are not counted as historical source candidates. The contract still verifies every recorded same-version and same-name candidate path and Git blob SHA, and it fails if the captured snapshot count drifts. This avoids treating a legitimate new forward migration as historical-source corruption while retaining the original provenance evidence.


## First SQL-body comparison pass — 2026-12-01

The user-supplied hosted-ledger JSON was retrieved from the Library for a read-only comparison. It contains 417 unique ledger records, covers versions `20260916002251` through `20261026141054`, and has SHA-256 `e59f041cd50da1256d42eee66096141e343dd7fc1bc17efa28b641adcd617a69`. The report was not copied into the repository.

A first pass fetched and compared all 78 active SQL files whose version exactly matches a hosted ledger version. It used the comparator's SQL lexical normalization approach (comments removed; whitespace collapsed outside quoted strings; quoted literals and dollar-quoted bodies retained).

| Result among 78 same-version candidates | Count |
|---|---:|
| Exact version and normalized filename identity | 68 |
| Same version, different filename suffix | 10 |
| Normalized SQL body matches | 38 |
| Normalized SQL body differs | 39 |
| Could not be normalized by the comparison pass | 1 |

The 39 body differences are important: a same-version/same-name filename match does not guarantee that the repository file contains the SQL represented by the hosted ledger. They must be treated as source discrepancies, not silently accepted as historical equivalents. The one unparsed candidate is `20260924232338_inpatient_transfer_movement_integrity.sql`; the lexical scanner ended inside a dollar-quoted state at the final function delimiter. Its body result is unresolved, not a match or a mismatch.

This pass is deliberately limited to the 78 same-version candidates. It does not yet compare the 182 same-name/different-version candidates or the remaining 157 entries with no filename candidate. The 417-entry report is parsed SQL-statement output, not a verified original migration archive; even normalized equality does not prove exact deployment provenance or PostgreSQL semantic equivalence.

### Next comparison work

1. Diagnose the dollar-quote parsing edge case for `20260924232338` without weakening malformed-SQL rejection.
2. Compare all same-name/different-version candidates against their corresponding ledger bodies.
3. Preserve per-entry identity and body results separately, including all mismatches and candidate multiplicity.
4. Only after this comparison, correlate exact matches and discrepancies with trusted release artifacts and authoritative catalog evidence.

No SQL migration file, hosted ledger, or database was modified during this comparison.
