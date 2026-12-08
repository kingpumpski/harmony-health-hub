# Hosted migration SQL recovery — 2026-12-08

## Result

A read-only query of the hosted project's `supabase_migrations.schema_migrations` relation established that the two previously unrecovered migration identities retain their executed SQL statement arrays in the hosted ledger.

| Version | Hosted ledger name | Statements | Recovered SQL characters | Hosted statement-array SHA-256 |
|---|---|---:|---:|---|
| `20260916002251` | `canonical_remote_schema` | 2,071 | 452,597 | `8b4b1e9d5d88ca1fe8ca88f3c01b161bb83f05a38c9730b0f785b486dec87e92` |
| `20260916003113` | `fix_start_imaging_order_queue_contract` | 1 | 844 | `06b65cf967c45244456d78061efb77aba27e1c3cb03079065a5a5531f456be04` |

The SQL arrays were extracted in bounded chunks as JSON, reconstructed in original array order, and validated against the hosted serialized-array lengths and statement counts. Each statement was trimmed and terminated with a semicolon to produce a readable archived SQL file. The database independently computed the SHA-256 hashes of both the original joined statement arrays and the exact archived SQL serialization. The recovered-file hashes are recorded in the manifest.

## Recovered evidence files

- `docs/engineering/recovered-sql-ledger/20260916002251_canonical_remote_schema.sql`
- `docs/engineering/recovered-sql-ledger/20260916003113_fix_start_imaging_order_queue_contract.sql`
- `docs/engineering/recovered-sql-ledger/manifest.json`

Neither exact-version file exists in the active `supabase/migrations` directory. Recovery is therefore kept under engineering evidence, not promoted to an active migration.

## Security and replay assessment

The recovered `canonical_remote_schema` is a large historical schema export (2,071 recorded statements). Its ledger identity and statement content are now recoverable, but this alone does not establish that it is safe to replay against an empty database, that all required external Supabase-managed objects are represented, or that its execution order is compatible with every local migration.

The recovered `start_imaging_order` function is especially important historical evidence: it is SECURITY DEFINER with `search_path = public`, updates the imaging order and associated department queue, and has no patient/facility-context assertion in this recorded body. It must not be treated as a current implementation. Later forward-only facility-context and SECURITY DEFINER hardening candidates must be evaluated in the correct order.

## What this resolves

- The hosted ledger contains the recorded SQL for both exact version/name identities.
- The prior claim that no SQL statement source could be recovered for these identities is superseded.
- The two historical sources can now be inspected and hashed without reconstructing their bodies from current catalog state.

## What remains blocked

- The 21 duplicate-version groups remain unresolved for clean replay.
- The two major historical collision groups at `20260912024500` and `20260912162000` still require provenance and schema/RLS/ACL reconciliation.
- The other hosted version/name mismatches and hosted versions absent from the active repository inventory still require source-by-source comparison.
- A disposable PostgreSQL clean-bootstrap and upgrade replay has not been completed.
- No production migration has been applied or authorized.

## Safety boundary

This recovery was read-only against the hosted database. It did not change the hosted schema, data, functions, grants, migration ledger, active migration directory, or application runtime. No SQL was executed from the recovered files. Automatic renumbering, historical-file mutation, replay and promotion remain prohibited until their independent evidence gates pass.

## Live imaging RPC cross-check — 2026-12-08

After recovering the historical statement, the current hosted catalog was inspected read-only for `public.start_imaging_order(uuid)`. The live function is SECURITY DEFINER with an empty `search_path`; its current definition:

- requires an authenticated radiology operational role;
- locks the imaging order before transition;
- asserts the patient's active facility context;
- rejects imaging-order/patient facility mismatch;
- requires the imaging order to be released and rejects closed encounters;
- validates the linked service order's patient, facility, related entity and department;
- locks the linked service order and requires its released state before transitioning;
- updates the service order, department queue and imaging order together;
- has execute ACL for `authenticated` and `service_role`, with no PUBLIC or anon execute grant in the inspected ACL.

The inspected live function body matches the hardened behavior represented by repository candidate `20261003120000_harden_patient_emergency_imaging_facility_context.sql`, not the recovered historical body from `20260916003113`. This is a live catalog observation; it is not proof that a particular local migration file was the exact deployment artifact. The repository's migration identity and replay blockers remain unchanged.

## Additional version/name mismatch source recovery

The seven hosted SQL bodies that differed from their same-version repository files were also recovered and archived under the same evidence directory. The manifest now contains nine verified hosted SQL exports: the two previously missing canonical identities plus these seven body-different version/name cases. Three other version/name mismatch cases were exact normalized SQL body matches and therefore remain represented by their local migration files rather than duplicate recovered copies.

The expanded reconciliation contract now checks the complete nine-version evidence set, each recovered file's UTF-8 byte length and SHA-256, and the prohibition against placing recovered files in `supabase/migrations`.
