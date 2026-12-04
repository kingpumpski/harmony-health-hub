import fs from 'node:fs';
import assert from 'node:assert/strict';

const migrationPath = 'supabase/migrations/20261204120000_harden_invoice_payment_reference_idempotency_and_open_state.sql';
const contractPath = 'supabase/tests/database/invoice_payment_reference_idempotency_contract.sql';
const packagePath = 'package.json';
const migration = fs.readFileSync(migrationPath, 'utf8');
const databaseContract = fs.readFileSync(contractPath, 'utf8');
const packageJson = JSON.parse(fs.readFileSync(packagePath, 'utf8'));

assert.match(migration, /CREATE OR REPLACE FUNCTION public\.pay_selected_invoice_items\(\s*_invoice_id uuid/i);
assert.match(migration, /FOR UPDATE/i);
assert.match(migration, /lower\(btrim\(p\.reference\)\)=lower\(v_reference\)/i);
assert.match(migration, /v_existing_item_ids IS DISTINCT FROM v_requested_item_ids/i);
assert.match(migration, /v_existing_payment\.method IS DISTINCT FROM v_method/i);
assert.match(migration, /v_invoice_status NOT IN \('pending','partially_paid'\)/i);
assert.match(migration, /assert_patient_facility_context\(v_patient_id\)/i);
assert.match(migration, /ii\.facility_id IS DISTINCT FROM v_invoice_facility/i);
assert.match(migration, /REVOKE ALL ON FUNCTION public\.pay_selected_invoice_items\(uuid,uuid\[\],text,text\) FROM PUBLIC, anon/i);
assert.match(migration, /GRANT EXECUTE ON FUNCTION public\.pay_selected_invoice_items\(uuid,uuid\[\],text,text\) TO authenticated, service_role/i);
assert.match(databaseContract, /SELECT plan\(10\)/i);
assert.match(databaseContract, /exact same invoice item set/i);
assert.equal(packageJson.scripts['test:invoice-payment-reference-idempotency'], 'node scripts/invoice-payment-reference-idempotency-contract.mjs');

console.log('invoice payment reference idempotency source contract passed');
