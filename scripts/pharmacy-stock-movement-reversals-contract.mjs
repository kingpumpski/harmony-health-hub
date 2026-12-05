import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const migration = readFileSync('supabase/migrations/20261205200000_add_pharmacy_stock_movement_reversals.sql','utf8');
const ledger = readFileSync('supabase/migrations/20261204170000_create_pharmacy_stock_movement_ledger.sql','utf8');
const stockControl = readFileSync('supabase/migrations/20261204200000_add_pharmacy_stock_control_workflow.sql','utf8');
const receipt = readFileSync('supabase/migrations/20261204190000_add_pharmacy_goods_receipt_posting_workflow.sql','utf8');
for (const token of [
  'reverses_movement_id','pharmacy_stock_reversal_requests',
  'create_pharmacy_stock_reversal_request','approve_pharmacy_stock_reversal_request',
  'reject_pharmacy_stock_reversal_request','get_pharmacy_stock_reversal_requests',
  'FOR UPDATE','requested_by = uid','-original.quantity_delta',
  'original.source_type NOT IN','gr.posted_movement_id = original.id',
  'sr.posted_movement_id = original.id','item.stock_quantity + req.quantity_delta < 0',
  "'stock_movement_reversal', original.id",'movement_type, quantity_delta',
  'ON public.pharmacy_stock_movements (reverses_movement_id)',
  'FROM PUBLIC, anon, authenticated, service_role','SET search_path = \'\''
]) assert.ok(migration.includes(token), `Missing reversal safeguard: ${token}`);
assert.ok(ledger.includes('pharmacy_stock_movements') && stockControl.includes('posted_movement_id=movement_id')
  && receipt.includes('posted_movement_id = movement_id'),
  'Reversal migration must depend on the existing immutable ledger and verified source links');
const test = readFileSync('supabase/tests/database/pharmacy-stock-movement-reversals-contract.sql','utf8');
assert.ok(test.includes('SELECT plan(18)'), 'pgTAP plan must match its 18 assertions');
assert.equal((test.match(/SELECT (?:has_|ok\()/g) ?? []).length, 18, 'Expected 18 pgTAP assertions');
const pharmacyUi = readFileSync('src/pages/Pharmacy.tsx','utf8');
for (const token of [
  "stock-reversals", "get_pharmacy_stock_reversal_requests",
  "create_pharmacy_stock_reversal_request", "approve_pharmacy_stock_reversal_request",
  "reject_pharmacy_stock_reversal_request", "request.requested_by === user?.id",
  "Request reversal", "movement.reverses_movement_id.slice(0,12)", "movement.reversed_by_movement_id.slice(0,12)", "stockReversalRequests.map"
]) assert.ok(pharmacyUi.includes(token), `Missing Pharmacy reversal UI contract: ${token}`);
console.log('Pharmacy stock-movement reversal source and UI contract passed.');
