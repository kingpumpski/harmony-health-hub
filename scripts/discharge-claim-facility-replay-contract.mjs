import fs from 'node:fs';
import assert from 'node:assert/strict';

const migrationPath = 'supabase/migrations/20261204130000_harden_discharge_claim_facility_and_active_replay_boundary.sql';
const contractPath = 'supabase/tests/database/discharge-claim-facility-replay-contract.sql';
const migration = fs.readFileSync(migrationPath, 'utf8');
const databaseContract = fs.readFileSync(contractPath, 'utf8');
const packageJson = JSON.parse(fs.readFileSync('package.json', 'utf8'));

assert.match(migration, /CREATE OR REPLACE FUNCTION public\.create_discharge_insurance_claim\(/i);
assert.match(migration, /assert_patient_facility_context\(v_patient_id\)/i);
assert.match(migration, /v_admission_facility IS DISTINCT FROM v_patient_facility/i);
assert.match(migration, /WHERE i\.id=v_invoice_id\s+FOR UPDATE/i);
assert.match(migration, /c\.status NOT IN \('voided','rejected'\)/i);
assert.match(migration, /WHERE c\.invoice_id=v_invoice_id\s+AND c\.status NOT IN/i);
assert.match(migration, /v_existing_payer IS DISTINCT FROM v_payer/i);
assert.match(migration, /v_existing_patient_id IS DISTINCT FROM v_patient_id/i);
assert.match(migration, /v_existing_facility_id IS DISTINCT FROM v_patient_facility/i);
assert.match(migration, /pg_catalog\.pg_advisory_xact_lock/i);
assert.match(migration, /REVOKE ALL ON FUNCTION public\.create_discharge_insurance_claim\(uuid,text,text\) FROM PUBLIC, anon/i);
assert.match(migration, /GRANT EXECUTE ON FUNCTION public\.create_discharge_insurance_claim\(uuid,text,text\) TO authenticated, service_role/i);
assert.match(databaseContract, /SELECT plan\(14\)/i);
assert.equal(packageJson.scripts['test:discharge-claim-facility-replay'], 'node scripts/discharge-claim-facility-replay-contract.mjs');

console.log('discharge claim facility/replay source contract passed');
