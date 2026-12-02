import assert from 'node:assert/strict';
import fs from 'node:fs';

const legacy = fs.readFileSync('supabase/migrations/20260912162001_hims_workflow_completion.sql', 'utf8');
const canonical = fs.readFileSync('supabase/migrations/20260911233000_phase2_service_order_payment_gating.sql', 'utf8');
const repair = fs.readFileSync('supabase/migrations/20261202110000_restore_service_order_rpc_only_write_boundary.sql', 'utf8');
const pgTap = fs.readFileSync('supabase/tests/database/service_order_rpc_only_write_boundary_contract.sql', 'utf8');

assert.match(canonical, /DROP POLICY IF EXISTS "staff update service orders"/i);
assert.match(legacy, /CREATE POLICY service_orders_release\s+ON public[.]service_orders FOR UPDATE TO authenticated/i);
assert.match(repair, /DROP POLICY IF EXISTS service_orders_release ON public[.]service_orders/i);
assert.match(repair, /REVOKE UPDATE ON TABLE public[.]service_orders FROM PUBLIC, anon, authenticated/i,
  'The forward repair must revoke the legacy table-level UPDATE grant as well as removing the RLS policy');
assert.doesNotMatch(repair, /DROP TABLE|TRUNCATE|DELETE FROM public[.]service_orders|ALTER TABLE public[.]service_orders/i);
assert.match(repair, /NOTIFY pgrst/);
assert.match(pgTap, /SELECT plan\(5\)/);
assert.match(pgTap, /service_orders_release/);
assert.match(pgTap, /cmd IN \('UPDATE', 'ALL'\)/);
assert.match(pgTap, /has_table_privilege/,
  'The database contract must verify the authenticated table-level UPDATE grant is revoked');
assert.match(pgTap, /release_service_order\(uuid,text\)/);
assert.match(pgTap, /mark_service_order_in_progress\(uuid\)/);
assert.match(pgTap, /complete_service_order\(uuid\)/);

console.log('[service-order-rpc-only-write-boundary] PASS: the legacy direct UPDATE policy is removed while authoritative lifecycle RPCs remain the intended write path.');
