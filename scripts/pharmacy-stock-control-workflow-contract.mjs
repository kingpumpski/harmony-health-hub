import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const migration = readFileSync('supabase/migrations/20261204200000_add_pharmacy_stock_control_workflow.sql','utf8');
const ledger = readFileSync('supabase/migrations/20261204170000_create_pharmacy_stock_movement_ledger.sql','utf8');
for (const token of [
  'pharmacy_stock_control_requests','adjustment','wastage','expiry',
  'create_pharmacy_stock_control_request','approve_pharmacy_stock_control_request',
  'reject_pharmacy_stock_control_request','get_pharmacy_stock_control_requests',
  'SET search_path = \'\'','FOR UPDATE','requested_by = uid',
  'stock_quantity + req.quantity_delta','posted_movement_id=movement_id',
  'FROM PUBLIC,anon,authenticated,service_role','FROM PUBLIC,anon',
  'GRANT EXECUTE ON FUNCTION public.approve_pharmacy_stock_control_request(uuid) TO authenticated'
]) assert.ok(migration.includes(token), `Missing stock-control safeguard: ${token}`);
assert.ok(ledger.includes("'adjustment'") && ledger.includes("'wastage'") && ledger.includes("'expiry'"),
  'Movement ledger must accept the controlled stock movement types');
console.log('Pharmacy stock-control source contract passed.');
