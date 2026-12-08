# Canonical remote baseline source-recovery review — 2026-12-08

## Executive result

The exact original SQL source for hosted migration `20260916002251 / canonical_remote_schema` remains **unrecovered**. Repository and branch-history inspection found no file with that migration identity and no verified source artifact that can safely be promoted as its original SQL.

This review adds evidence about the most obvious historical recovery branch. It does not authorize reconstruction, migration renumbering, ledger repair, or database replay.

## Evidence reviewed

| Evidence | Result | Interpretation |
|---|---|---|
| Hosted ledger export supplied for this reconciliation | Contains the `20260916002251 / canonical_remote_schema` record and a 2,071-element `statements` array | Useful forensic evidence; the export is not independently identified as the original migration file or its byte-for-byte source |
| Governance branch `chore/forward-only-migration-governance` at `55f2efd8543b1ceeaafa8526f89d39378d0dcc71` | No active migration file named `20260916002251_canonical_remote_schema.sql` | No exact active source recovered |
| `docs/PRODUCTION_MIGRATION_BASELINE.md` on the governance branch | Explicitly records the first two hosted migrations as absent from `supabase/migrations` and says their exact SQL has not been recovered | Existing provenance record remains accurate |
| Branch `fix/production-migration-baseline-reconciliation` at `d93a94c1f45925cdca0df6d83e7d4b78a16a0922` | Contains `scripts/production-migration-baseline-gate.mjs`, its contract, `supabase/production-migration-baseline.json`, and a baseline report; no migration source file named for `canonical_remote_schema` | This branch contributes process-safety controls, not the missing historical SQL |
| Git comparison: governance branch as base, baseline-reconciliation branch as head | Diverged; baseline branch is 20 commits ahead and 1,211 behind; merge base `bc94e957ecfe34c55a31af7c8ef16821f36aa886` | Do not merge the branch wholesale into the current governance PR |
| Branch search for `baseline` | Returned `fix/production-migration-baseline-reconciliation` as the baseline-named branch | The candidate branch was inspected; its tree does not contain the original baseline SQL |

## Interpretation of the exported statement array

The uploaded export includes 2,071 SQL statement strings for the baseline record. These are valuable forensic material and should be retained with the export checksum and provenance metadata.

They are **not automatically equivalent to an original migration source file**. The available evidence does not establish whether the array was captured directly from the original deployed migration artifact, reconstructed from another source, transformed by an export process, or reordered/normalized. Joining the strings and assigning the result the original migration filename would therefore overstate provenance.

The statement array may support a future independent reconstruction exercise, but only after its capture method and statement ordering are independently established. Any reconstructed SQL must remain outside `supabase/migrations/` and be labelled as a reconstruction candidate until independently verified.

## Safe recovery path

1. Request the original migration artifact or immutable deployment bundle from the environment/operator that performed the initial production bootstrap.
2. Obtain provenance metadata: source repository/commit, artifact checksum, capture timestamp, and the exact mechanism used to extract the 2,071 statements.
3. Compare the recovered source against the exported statement array using a SQL-aware, quote-preserving comparison. Report statement-order differences separately from textual differences.
4. Compare the recovered source's resulting schema against the read-only hosted catalog and the first known post-baseline migrations. Do not infer that a matching live schema proves byte-for-byte source identity.
5. Keep any unverified reconstruction in `docs/engineering/migration-source-candidates/` as an inactive candidate, never in the active migration directory.
6. Only after source provenance and all other migration identities are reconciled, run clean bootstrap and upgrade replay on an isolated PostgreSQL 17/Supabase environment.

## Disposition

- Baseline source: **unresolved / recovery required**.
- Uploaded statement array: **forensic evidence only; provenance not independently verified**.
- Baseline-reconciliation branch: **do not merge wholesale**; it is substantially behind and diverged.
- Historical migration files and hosted migration ledger: **unchanged**.
- Hosted database: **read-only; no DDL, migration apply, reset, or ledger edit performed**.
- Clean replay: **not authorized and remains blocked by the 21 duplicate timestamp groups**.

## Next gate

The next useful input is the immutable original baseline artifact or independently verifiable export provenance. Without that, creating a new `canonical_remote_schema` migration would fabricate historical identity and could make a fresh install diverge from the deployed system.
