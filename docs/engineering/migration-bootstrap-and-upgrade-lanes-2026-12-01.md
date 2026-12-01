# Separate migration lanes: fresh bootstrap and existing-environment upgrade — 2026-12-01

## Decision

Do not try to make one ambiguous historical migration directory serve both a clean installation and an already-running environment. The repository currently has two different problems:

- The captured hosted ledger begins at `20260916002251_canonical_remote_schema` and contains 417 version identities through `20261026141054`.
- The active repository migration directory contains 666 SQL files, 21 duplicate timestamp groups (44 files), and no active `20260916002251_canonical_remote_schema.sql` source. The uploaded SQL ledger report contains a candidate baseline payload, but the report's statement representation is not proven byte-identical to the original deployed file.

The candidate baseline timestamp is earlier than the repository's September 12–15 development migrations. Adding it to the existing active directory would therefore place it after those files on a clean replay. That does not reproduce the hosted ledger's starting point.

## Lane A — existing environments

**Purpose:** safely upgrade a database that already has a known Supabase migration ledger and existing schema/data.

1. Capture the exact target project's migration ledger and a read-only schema/security catalog snapshot.
2. Reconcile each ledger identity against the original applied SQL where available. Record version, name, source provenance, and checksum separately; a filename match is not body proof.
3. Preserve applied migration identities. Do not rename, delete, reorder, or reapply historical migrations.
4. Generate only forward-only corrections whose versions are strictly later than the verified target ledger head.
5. Test upgrades from a representative schema/ledger snapshot on an isolated PostgreSQL 17/Supabase environment.
6. Verify schema objects, RPC signatures/definitions, grants, RLS policies, triggers, constraints, indexes, and application call paths before an operator-authorized deployment.

**Current status:** blocked. The active directory has duplicate identities and incomplete source provenance. The production migration workflow must not be used to bypass those gates.

## Lane B — fresh environments

**Purpose:** provision a new, empty database without replaying the uncertain pre-baseline development history.

1. Recover the original baseline source if it can be independently authenticated. Otherwise, produce a separately labelled, dated schema-only bootstrap snapshot from an explicitly approved source environment. Never call a current snapshot the missing September 16 historical baseline.
2. Include all required schemas, extensions, custom types, tables, constraints, indexes, sequences/identity definitions, functions, triggers, grants/default privileges, RLS policies, storage policies, and required reference data. Record objects intentionally managed by Supabase or external provisioning separately.
3. Store the bootstrap as an immutable, versioned artifact in a dedicated bootstrap package/configuration. Keep it outside the existing active migration chain until the CLI invocation and project-root isolation have been proven with the installed Supabase CLI.
4. Apply the bootstrap only to a newly created empty test database. Verify the resulting catalog against the exact source snapshot.
5. Apply the post-bootstrap forward migrations and run the full database, security, and application contract suites.
6. Record bootstrap artifact hash, source project/ref, source schema capture time, tool/CLI versions, and test database version in the release manifest.

**Current status:** design only. No new bootstrap path, config, or schema snapshot has been created or approved.

## Convergence requirement

The two lanes may share one future forward-migration stream only after a catalog-level comparison proves that they reach the same canonical schema and security state. The convergence comparison must include:

- Tables, columns, types, nullability, defaults, primary/foreign/unique/check constraints, and indexes.
- Functions and overloads, return types, SECURITY DEFINER/INVOKER mode, owners, search_path configuration, and EXECUTE grants.
- RLS enabled/forced state, policy command/roles/USING/WITH CHECK, table ACLs, and default privileges.
- Triggers, sequences/identity, extensions, storage policies, and required reference data.
- Application/RPC compatibility and facility/tenant isolation.

Matching table names or a successful frontend build is not sufficient evidence of convergence.

## Required test matrix

| Test | Lane A: existing environment | Lane B: fresh environment |
|---|---|---|
| Starting point | Captured representative schema plus verified ledger | Empty PostgreSQL/Supabase database |
| Migration source | Verified existing lineage plus forward corrections | Approved bootstrap artifact plus post-bootstrap migrations |
| Data handling | Preserve existing data; test any backfill with synthetic fixtures | Seed only approved reference/configuration data |
| Security checks | Compare effective privileges and RLS before/after | Assert complete grants, policies and function ACLs after bootstrap |
| Acceptance | Upgrade completes without identity repair shortcuts or data loss | Bootstrap replay is deterministic and catalog matches source |
| Release | Separate operator authorization required | Separate environment provisioning approval required |

Both lanes must run the same application-level contracts after reaching the agreed canonical state.

## Explicit prohibitions

- Do not insert the recovered September baseline into the existing active directory without proving correct chronology.
- Do not replay a current production snapshot over an existing database.
- Do not mark missing or duplicate historical versions as applied to obtain a green CI result.
- Do not weaken the duplicate-version gate.
- Do not silently discard or renumber historical SQL.
- Do not make production DDL, DML, migration-ledger, reset, or settings changes as part of this design work.

## Next decision gates

1. Finish source-body comparison for the 417-record report against all available repository candidates.
2. Obtain an authoritative, complete schema-only export and record its provenance.
3. Decide whether the original September baseline is recoverable or whether a new, separately labelled bootstrap artifact is required.
4. Verify the exact Supabase CLI support for an isolated bootstrap workdir/configuration before implementing it; do not assume alternate migration-path behavior.
5. Resolve the 21 duplicate groups and the two major clinical schema/state-model conflicts.
6. Prove both lanes on disposable databases and prove convergence before proposing a shared forward stream.

Until these gates pass, PR #444 remains a migration-governance and reconciliation branch, not a completed release-ready migration chain.
