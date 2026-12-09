# Live laboratory panel workflow gap — 2026-12-09

## Executive summary

The hosted database contains the laboratory panel tables and two guarded panel RPCs, but it does not contain the complete encounter-ordering and paid-panel expansion workflow defined by the repository. The live panel tables also have client-role table grants that contradict the repository's explicit revoke-all posture. RLS is enabled without policies, so row access remains default-denied; the broad grants are still unnecessary and create a future policy-change hazard.

This is a live schema/function parity issue, not a reason to edit historical migrations or immediately change production privileges.

## Live catalog evidence (read-only)

### Tables and RLS

- `public.lab_test_groups` and `public.lab_test_group_items` both exist.
- RLS is enabled on both tables.
- Neither table has an RLS policy.
- The current ACL catalog grants anon and authenticated broad table privileges, including SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER and MAINTAIN.
- With RLS enabled and no applicable policy, client row operations are denied by RLS despite the table-level grants. The grant state nevertheless conflicts with the least-privilege design and could become unsafe if a permissive policy is later added.

### Schema objects and functions

The live database has:
- `lab_orders.group_id`
- `lab_orders.parent_order_id`
- `lab_test_catalogue.sample_quantity`
- `get_laboratory_test_groups(boolean)` — SECURITY DEFINER, empty search_path, authenticated EXECUTE, anon denied.
- `save_laboratory_test_group(uuid,text,text,text,numeric,uuid[],boolean)` — SECURITY DEFINER, empty search_path, authenticated EXECUTE, anon denied.

The live database does not currently expose:
- `create_encounter_lab_panel_order(uuid,uuid,text,text)`
- `expand_paid_laboratory_panel(uuid)`
- `expand_paid_laboratory_panel_after_release()`
- The associated `service_orders` paid-panel expansion trigger.

The application source and migration contract expect encounter panel ordering and paid-panel child-test expansion. Therefore, the full panel workflow is not confirmed operational against the current hosted schema.

### Migration provenance

The local source files:
- `20261013180000_laboratory_test_panels.sql`
- `20261015060000_reconcile_missing_laboratory_objects.sql`

do not appear as matching records in the hosted migration ledger. The hosted ledger currently records no migration named `laboratory_test_panels` or `reconcile_missing_laboratory_objects`.

A later forward-only migration already exists:
- `20261127100100_harden_laboratory_panel_table_privileges_and_timestamp_trigger.sql`

It revokes all direct table privileges from PUBLIC, anon and authenticated, and pins `ensure_updated_at()` to an empty search_path. It is later than the current hosted ledger maximum but is not yet recorded in the hosted ledger.

## Required engineering sequence

1. Resolve the canonical baseline, duplicate migration identities and migration chronology.
2. Reconstruct which portions of the two unledgered laboratory migrations were actually deployed and which were not; do not infer this from table existence alone.
3. In isolated PostgreSQL 17, replay the canonical laboratory schema sources in chronological order and run the 27-assertion laboratory missing-objects contract plus panel-access, workflow and privilege contracts.
4. Verify that the encounter-ordering RPC, paid-panel expansion functions and trigger are present and that the panel tariff is released only through the parent service-order payment gate.
5. Verify the two panel tables have no direct client privileges and that access remains through the guarded, facility-scoped RPCs.
6. Only after those gates pass, prepare the approved forward-only migration sequence. Do not apply to production from this investigation.

## Safety

All hosted inspection was read-only. No table grants, RLS policies, functions, triggers, migrations or production data were changed.
