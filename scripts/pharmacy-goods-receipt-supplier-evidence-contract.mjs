import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';

const migration = readFileSync('supabase/migrations/20261205210000_add_pharmacy_goods_receipt_supplier_evidence.sql','utf8');
for (const token of [
  "'pharmacy-supplier-evidence'", 'public', '10485760',
  "ARRAY['application/pdf','image/jpeg','image/png']",
  'pharmacy_goods_receipt_evidence','private.can_access_pharmacy_goods_receipt_evidence',
  'hms_current_user_is_test_user','hms_test_facility_id',
  "gr.status = 'pending'", 'storage.objects', "o.metadata->>'size'",
  "o.metadata->>'mimetype'", 'o.owner = uid', 'MAX(e.version)',
  'register_pharmacy_goods_receipt_evidence','get_pharmacy_goods_receipt_evidence',
  'FROM PUBLIC, anon, authenticated, service_role','SET search_path = \'\''
]) assert.ok(migration.includes(token), `Missing supplier-evidence safeguard: ${token}`);

const receiptMigration = readFileSync('supabase/migrations/20261204190000_add_pharmacy_goods_receipt_posting_workflow.sql','utf8');
assert.ok(receiptMigration.includes('facility_id uuid') && receiptMigration.includes('posted_movement_id'),
  'Supplier evidence must depend on facility-scoped, posted Goods Receipts');

const test = readFileSync('supabase/tests/database/pharmacy-goods-receipt-supplier-evidence-contract.sql','utf8');
assert.ok(test.includes('SELECT plan(17)'), 'pgTAP plan must match its 17 assertions');
assert.equal((test.match(/SELECT (?:has_|ok\()/g) ?? []).length, 17, 'Expected 17 pgTAP assertions');

const pharmacyUi = readFileSync('src/pages/Pharmacy.tsx','utf8');
for (const token of [
  "pharmacy-supplier-evidence", 'register_pharmacy_goods_receipt_evidence',
  'get_pharmacy_goods_receipt_evidence', 'Attach invoice / delivery note',
  'Create secure link', 'SHA-256', 'crypto.subtle.digest'
]) assert.ok(pharmacyUi.includes(token), `Missing supplier-evidence UI contract: ${token}`);

console.log('Pharmacy Goods Receipt supplier-evidence source and UI contract passed.');
