# Admission entrypoint source-provenance findings — 2026-12-09

## Scope

Read-only follow-up to hosted-ledger comparison tranche 06. This note records local migration source defects, hosted ledger identity, later migration behavior, and current live function state. It does not authorize editing historical migrations or changing the hosted database.

## Findings

### 1. Local migration 20260924232338

- Local file: `supabase/migrations/20260924232338_inpatient_transfer_movement_integrity.sql`
- Hosted ledger identity: present as `20260924232338 / inpatient_transfer_movement_integrity`.
- Local source contains `AS $` for the `create_patient_admission` function, followed later by `$$;`.
- The hosted ledger statement body for this migration uses a valid `AS $$` opener and `$$;` closer at that function.
- The local SQL normalizer therefore reports an unterminated dollar-quoted token. It is not classified as a body match or a normalized difference in tranche 06.

### 2. Local migration 20260913002000

- Local file: `supabase/migrations/20260913002000_patient_hub_workflow_entrypoints.sql`
- The `create_patient_admission` definition also contains a single-dollar `AS $` opener followed by a double-dollar terminator.
- A read-only lookup of the hosted migration ledger returned no row for version `20260913002000`.
- This file is outside tranche 06 because it has no matching hosted version/name pair. It is an additional clean-bootstrap/source-reconciliation risk, not a new hosted-ledger comparison result.

### 3. Current live function and later source

The live `public.create_patient_admission(uuid,text,text,text)` definition is valid and currently has:
- `SECURITY DEFINER` with an empty `search_path`;
- an authentication check and role checks for admin, practitioner, nurse, and midwife;
- explicit EXECUTE for authenticated and service_role, with no EXECUTE for anon.

The later repository migration `20261005153000_reconcile_authenticated_entrypoints_and_edge_schema_inventory.sql` defines the wrapper using a tagged `$function$` body and explicitly grants authenticated execution. `20261004231000_pin_remaining_patient_ai_billing_wrappers.sql` also reasserts authenticated execution. The live function's role checks and grants are consistent with these later sources.

The repository migration `20260925231500_harden_patient_admission_wrapper_execute.sql` is not present in the hosted ledger, and its revoke-authenticated intent is superseded by the later explicit grants above. It must not be treated as an outstanding live ACL defect or used as the basis for an unreviewed revoke.

## Engineering disposition

1. Preserve both malformed historical/local SQL files as evidence until their provenance and intended bootstrap role are established.
2. Do not rewrite either historical migration in place and do not replay or repair the hosted ledger.
3. Resolve the canonical baseline and duplicate-version chronology before deciding how unrecorded local migrations should be treated in a clean bootstrap.
4. In the isolated replay plan, record these files as parse blockers and test the later canonical function definition separately.
5. Keep the live admission wrapper authorization contract: authenticated callers are role-checked; anon execution remains denied. Any future privilege change requires a fresh caller/dependency review and explicit approval.

## Safety

All hosted queries used for this note were read-only. No DDL, ACL change, migration apply, reset, or replay was performed.
