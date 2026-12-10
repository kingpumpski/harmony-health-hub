# Hosted migration ledger body-comparison progress — 2026-12-09

## Current scope

- Governance branch: `chore/forward-only-migration-governance`
- Reviewed source head for tranche 26: `6175db66910458c047b7ef6d3462480429be00ae` (tranche evidence commits follow).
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
| 06 | 51–60 | 10 | 10 | 3 | 6 | 0 |
| 07 | 61–70 | 10 | 10 | 8 | 2 | 0 |
| 08 | 71–80 | 10 | 10 | 8 | 2 | 0 |
| 09 | 81–90 | 10 | 10 | 5 | 5 | 0 |
| 10 | 91–100 | 10 | 10 | 3 | 7 | 0 |
| 11 | 101–110 | 10 | 10 | 7 | 3 | 0 |
| 12 | 111–120 | 10 | 10 | 8 | 2 | 0 |
| 13 | 121–130 | 10 | 10 | 9 | 1 | 0 |
| 14 | 131–140 | 10 | 10 | 3 | 7 | 0 |
| 15 | 141–150 | 10 | 10 | 2 | 8 | 0 |
| 16 | 151–160 | 10 | 10 | 0 | 10 | 0 |
| 17 | 161–170 | 10 | 10 | 3 | 7 | 0 |
| 18 | 171–180 | 10 | 10 | 3 | 7 | 0 |
| 19 | 181–190 | 9 | 10 | 4 | 6 | 0 |
| 20 | 191–200 | 10 | 10 | 8 | 2 | 0 |
| 21 | 201–210 | 10 | 10 | 5 | 5 | 0 |
| 22 | 211–220 | 10 | 10 | 7 | 3 | 0 |
| 23 | 221–230 | 10 | 10 | 8 | 2 | 0 |
| 24 | 231–240 | 10 | 10 | 3 | 7 | 0 |
| 25 | 241–250 | 10 | 10 | 5 | 5 | 0 |
| 26 | 251–258 | 9 | 9 | 9 | 0 | 0 |
| **Total** | **1–258** | **258** | **261** | **145** | **115** | **0** |

Tranche 06 contains one additional normalization error, so its 10 pairings comprise 3 normalized matches, 6 normalized differences, and 1 unclassified malformed local source. Tranches 07–26 had no normalization or fetch errors.

Detailed machine-readable and Markdown records:
- `hosted-ledger-body-comparison-tranche-01-2026-12-08.json` / `.md`
- `hosted-ledger-body-comparison-tranche-02-2026-12-08.json` / `.md`
- `hosted-ledger-body-comparison-tranche-03-2026-12-08.json` / `.md`
- `hosted-ledger-body-comparison-tranche-04-2026-12-08.json` / `.md`
- `hosted-ledger-body-comparison-tranche-05-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-06-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-07-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-08-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-09-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-10-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-11-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-12-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-13-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-14-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-15-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-16-2026-12-09.json` / `.md`
- `hosted-ledger-body-comparison-tranche-17-2026-12-10.json` / `.md`
- `hosted-ledger-body-comparison-tranche-18-2026-12-10.json` / `.md`
- `hosted-ledger-body-comparison-tranche-19-2026-12-10.json` / `.md`
- `hosted-ledger-body-comparison-tranche-20-2026-12-10.json` / `.md`
- `hosted-ledger-body-comparison-tranche-21-2026-12-10.json` / `.md`
- `hosted-ledger-body-comparison-tranche-22-2026-12-10.json` / `.md`
- `hosted-ledger-body-comparison-tranche-23-2026-12-10.json` / `.md`
- `hosted-ledger-body-comparison-tranche-24-2026-12-10.json` / `.md`
- `hosted-ledger-body-comparison-tranche-25-2026-12-10.json` / `.md`
- `hosted-ledger-body-comparison-tranche-26-2026-12-10.json` / `.md`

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

The 115 normalized differences found across all 261 pairings require source-level triage. Tranche 10's seven differences concern ward/inpatient facility boundaries, workspace visibility and role authorization and should be prioritized for exact source review. They must not be resolved by renaming, overwriting, deleting, or reordering historical migrations. Differences may represent substantive SQL changes, statement-export formatting/assembly differences, or competing source histories; each needs a focused review against the exact ledger statements and immutable source provenance.

## Remaining work

- Candidate-to-ledger body comparison is complete for all 258 candidate files / 261 pairings. Next, complete exact source-level triage of the 115 normalized differences.
- Triage all 115 normalized differences by exact source diff, not by filename alone.
- Resolve the malformed local dollar-quote delimiter in `20260924232338_inpatient_transfer_movement_integrity.sql` through a documented forward-only correction after checking dependent function definitions and migration ordering; do not rewrite the historical file.
- Investigate the additional unledgered local parse blocker in `20260913002000_patient_hub_workflow_entrypoints.sql`; its `create_patient_admission` definition also uses a malformed single-dollar opener. The current live function is valid and later migrations re-establish its role checks and authenticated execution. See `admission-entrypoint-source-provenance-2026-12-09.md`.
- Produce a complete 417-record identity/body status matrix, including ledger rows with no candidate.
- Recover and independently verify the original `20260916002251 / canonical_remote_schema` source; the statement export alone is not accepted as byte-for-byte provenance.
- Reconcile all 21 duplicate timestamp groups without modifying historical migration identities.
- Validate and schedule the existing nursing forward-repair pair only after migration gates: live `create_nursing_shift_handover` references a missing `ward_id` column, and authenticated direct table writes remain possible until `20261127103000` is applied. See `live-nursing-workflow-gap-2026-12-09.md`.
- Resolve the laboratory panel live gap: hosted tables exist, but client table grants contradict source revokes, while encounter-ordering and paid-panel expansion RPCs/triggers are missing. See `live-laboratory-panel-gap-2026-12-09.md`.
- Review the Supabase advisor findings in `security-performance-advisor-triage-2026-12-09.md`; avoid blanket SECURITY DEFINER revokes or index drops.
- Preserve the tranche 10 ward/inpatient supplemental triage: five differences were token-level formatting-only, one had redundant UNION aliases, and one older legacy-ward predicate differed behaviorally. The current live workspace function is later-hardened by `20261005110200_reconcile_inpatient_workspace_facility_boundaries.sql`. See `ward-facility-source-triage-2026-12-09.md`.
- Only after the source/identity gates pass, execute clean bootstrap and upgrade replay in an isolated PostgreSQL 17/Supabase environment.

## Safety / disposition

No migration SQL was changed. No hosted DDL, migration apply, reset, ledger repair, Auth/Storage setting change, extension install, or replay was performed. PR #444 remains draft and not merge-ready.
