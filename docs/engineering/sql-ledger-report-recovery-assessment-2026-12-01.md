# SQL ledger report recovery assessment — 2026-12-01

## Evidence inspected

The user-provided `Pasted text(1).txt` report was parsed as JSON from its complete uploaded bytes.

- File size: 2,571,885 bytes
- SHA-256: `e59f041cd50da1256d42eee66096141e343dd7fc1bc17efa28b641adcd617a69`
- Records: 417
- Unique migration versions: 417
- Version range: `20260916002251`–`20261026141054`
- Every record contains a version, name and non-empty SQL statement array.
- The report's record count matches the previously captured 417-entry hosted migration ledger snapshot.

## Recovered source evidence

| Version | Ledger name | SQL statements | Assessment |
|---|---|---:|---|
| `20260916002251` | `canonical_remote_schema` | 2,071 | Full schema-baseline SQL is present in the report |
| `20260916003113` | `fix_start_imaging_order_queue_contract` | 1 | Full imaging-order queue function repair is present |

The two corresponding files are absent from the current PR branch. The baseline SQL is approximately 446 KB before formatting. The imaging repair replaces `start_imaging_order(uuid)`, updates the matching department queue row, and sets its execution grants.

## Important ordering decision

**Do not copy the canonical baseline directly into the active migration directory yet.** Its timestamp is 2026-09-16, while the repository contains numerous 2026-09-12 through 2026-09-15 migrations. Inserting the baseline under its original version would cause it to run after those earlier files on a clean replay. That is not a valid bootstrap sequence unless the earlier files are proven to be part of the intended pre-baseline chain.

The hosted ledger snapshot begins at the canonical baseline and has 417 entries. The repository snapshot previously audited had 666 active migration files, only 68 exact version/name source identities, 10 version/name mismatches, and 339 hosted ledger versions absent by version. The SQL report is therefore a material source-recovery breakthrough, but it does not automatically make the repository's mixed pre-baseline and post-baseline migration tree replayable.

## Safe remediation path

1. Preserve the report unchanged and retain its SHA-256.
2. Extract recovered SQL into this archival evidence area, not `supabase/migrations`.
3. Compare all 417 report records against the captured hosted ledger identities and repository source files.
4. Verify the baseline's complete object coverage, extensions, Supabase-managed dependencies, roles, grants, RLS policies, triggers, functions and storage policies.
5. Treat the canonical baseline as a separate new-environment bootstrap candidate. Validate it on a disposable Supabase-compatible PostgreSQL environment before approving that role.
6. For existing installations, use forward-only reconciliation migrations; never reapply the baseline over an already populated production schema.
7. Resolve all 21 duplicate timestamp groups independently. In particular, the clinical schema collision at `20260912024500` and divergent service-order state model at `20260912162000` remain blocked pending semantic reconciliation.
8. Run clean bootstrap and upgrade-path tests separately. Do not edit the hosted migration ledger or weaken the duplicate-version preflight to obtain a green CI result.

## Recovery utility regression coverage

The extraction utility now preflights every planned SQL filename and the manifest path before writing any output. If a destination already exists, it stops before writing any new recovery files. This protects an earlier archive from accidental partial overwrite on a repeated run.

A synthetic regression contract, `scripts/recover-sql-ledger-migrations-contract.mjs`, covers:
- Default extraction of the two initially missing records and `--all` extraction.
- SQL statement terminator/newline formatting and manifest counts.
- Duplicate version and malformed statement rejection before output creation.
- Refusal to write under `supabase/migrations`.
- Existing-file collision handling without partial output.

The contract is included in `npm run test:migration-parity`. It uses synthetic fixtures and does not establish that all 417 uploaded report records are semantically equivalent to the deployed source SQL. The actual user report has not yet been extracted into the repository or compared against the 666-file active migration tree. The latest PR head has not yet produced a workflow result for this change, so the regression is staged but not yet CI-verified.

## 417-record source comparison utility

Added `scripts/compare-sql-ledger-sources.mjs` to compare the uploaded ledger report against a local checkout's `supabase/migrations` directory. It produces JSON and Markdown inventories, without editing migration SQL.

For each hosted ledger record, it independently reports:
- Exact version + normalized filename identity.
- Same version but a different filename suffix.
- Same normalized filename suffix under another version.
- No filename candidate.
- Whether a candidate's normalized SQL body matches the report's reconstructed SQL.

The SQL normalizer removes line/block comments and collapses whitespace outside single-quoted strings, quoted identifiers and dollar-quoted bodies. This is a conservative textual comparison aid, not a PostgreSQL parser or semantic-equivalence proof. A normalized body match does not prove that the file was the exact historical source applied to the hosted database. The report stores local file SHA-256 values, but these are not Git blob IDs or hosted migration checksums.

Run from the repository root after saving the uploaded JSON report locally:

```bash
node scripts/compare-sql-ledger-sources.mjs \
  --input /path/to/sql-ledger-report.json \
  --migrations supabase/migrations \
  --output docs/engineering/sql-ledger-source-comparison.json
```

The script writes a matching Markdown summary beside the JSON output and refuses to overwrite either report. Its synthetic regression contract covers exact identities, alternate filename versions, same-version alternate suffixes, normalized SQL matches, body differences, missing candidates and malformed ledger input. Both the recovery and comparison regression contracts are wired into `npm run test:migration-parity`.

The repository branch currently contains 666 versioned SQL files in `supabase/migrations`. The comparison has not yet been run against the uploaded 417-record report in a full local checkout, and the new CI checks have not yet returned a workflow result. Therefore no revised body-match counts are claimed here.

## Repeatable extraction utility

`scripts/recover-sql-ledger-migrations.mjs` validates ledger uniqueness and SQL presence, hashes the original report and extracted SQL, and writes recovered files only to an archival output directory. By default it extracts the two missing records; `--all` exports all records. It explicitly refuses output under `supabase/migrations`.

Example:

```bash
node scripts/recover-sql-ledger-migrations.mjs --input /path/to/sql-ledger-report.json
```

The extracted files are recovery evidence, not approved executable migrations. No hosted database writes or migration applications were performed during this assessment.


## Targeted extraction verification (2026-12-01)

The repository's `scripts/recover-sql-ledger-migrations.mjs` was executed against the exact uploaded report in an isolated evidence directory outside `supabase/migrations`.

- Input SHA-256: `e59f041cd50da1256d42eee66096141e343dd7fc1bc17efa28b641adcd617a69`.
- Input validation: 417 records, 417 unique migration versions; all rows contained a non-empty SQL statement array.
- `20260916002251_canonical_remote_schema.sql`: 2,071 statements; extracted SQL SHA-256 `80e615342752bbbdb0bf154b779dc511fa74e0cff2d731635571a5944572b5aa`.
- `20260916003113_fix_start_imaging_order_queue_contract.sql`: 1 statement; extracted SQL SHA-256 `b83b4100d3a3383d6644f3d2a0c3ff0a79b8ceb4c7a95ea7da3503b1e9c4b5be`.
- A recovery manifest was generated with the source and output hashes. The two SQL files were packaged as a local evidence archive for review; they were not added to the active migration directory or applied to any database.

This verifies extraction integrity against the uploaded report, not byte identity with the original deployed migration files or semantic equivalence to a historical Git source. The complete 417-record comparison against all repository migration candidates remains outstanding. The recovered September baseline must remain a separately reviewed bootstrap candidate until chronology, provenance, Supabase-managed dependencies, grants, RLS, and disposable replay are verified.

No production DDL/DML, migration-ledger update, reset, or hosted database change was performed.
