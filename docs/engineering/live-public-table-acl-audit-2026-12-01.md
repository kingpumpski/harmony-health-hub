# Live public-schema privilege audit — 2026-12-01

## Scope and evidence

Read-only catalog inspection was performed against the active Supabase project `harmony-health-hub` (project ref `ygqoptvezotdqhtimdkr`). No DDL, DML, grants, revokes, resets, or migration-ledger changes were executed.

The live migration ledger contains 417 records, from `20260916002251` through `20261026141054`.

## Findings

### Existing table privileges

The public schema contains 156 base tables; all 156 currently have RLS enabled and none have RLS disabled.

Despite RLS being enabled, the live catalog reports:

| Privilege | anon | authenticated |
|---|---:|---:|
| TRUNCATE | 111 tables | 127 tables |
| MAINTAIN | 111 tables | 132 tables |
| TRIGGER | 111 tables | 127 tables |

The selected clinical, laboratory, patient, service-order, finance and permission tables also have broad table-level grants. RLS does not govern TRUNCATE, and the additional maintenance/trigger/reference privileges are not needed for normal application requests.

The current policies involving `anon` or `PUBLIC` were inspected: the ten policies returned are deny-all policies; no anonymous/public allow policy was found. No public views or materialized views were present in the inspected schema.

### Default privileges

The live `pg_default_acl` catalog contains broad table defaults for both `postgres` and `supabase_admin`:

- `anon`: `arwdDxtm` (INSERT, SELECT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN)
- `authenticated`: the same broad table privileges.

The sequence defaults also grant `anon` and `authenticated` sequence privileges. Function defaults grant EXECUTE to `anon` and `authenticated`.

The existing migration `20260929200000_secure_default_function_execute_privileges.sql` is not present in the live migration ledger. Its timestamp is one of the unresolved duplicate-version groups, so its default-function hardening has not been applied. The already-applied `20260930105125_enforce_facility_owned_record_read_boundaries.sql` establishes restrictive facility read policies but does not remove the broad table grants.

A separate catalog check found 341 public functions: only one is currently executable by `anon`, and that function is not SECURITY DEFINER. Thus the most immediate observed exposure is the table/sequence privilege posture and the defaults for future objects, rather than a large set of anonymous SECURITY DEFINER RPCs.

## Forward-only correction prepared

A new candidate migration, `20261201100000_harden_public_table_privilege_defaults.sql`, is staged in the migration-governance branch. It:

1. Revokes all existing public-table privileges from `anon`.
2. Preserves authenticated row-level DML grants, but removes TRUNCATE, REFERENCES, TRIGGER and MAINTAIN from authenticated.
3. Revokes existing public-sequence privileges from `anon`.
4. Corrects default table and sequence privileges for both `postgres` and `supabase_admin`.
5. Revokes default function EXECUTE for PUBLIC, anon and authenticated so new RPCs require explicit grants.

A pgTAP database contract and a static regression check accompany the candidate.

## Deployment safety

This migration is **not applied**. The live database has no separate staging project available in the connected Supabase account, and the migration chain still fails closed on 21 duplicate timestamp groups. The new migration must remain unmerged/unapplied until the historical identity and collision blockers are reconciled, and until a disposable PostgreSQL/Supabase replay proves the migration and all existing application workflows remain valid.

Do not resolve this by editing historical migrations, changing the hosted migration ledger manually, or granting broad access back to clients.