import fs from 'node:fs';
import assert from 'node:assert/strict';

const migrationPath = 'supabase/migrations/20261204150000_lock_insurance_claim_paid_amount_to_settlement.sql';
const contractPath = 'supabase/tests/database/insurance-claim-settlement-write-boundary-contract.sql';
const pagePath = 'src/pages/InsuranceClaims.tsx';
const migration = fs.readFileSync(migrationPath, 'utf8');
const databaseContract = fs.readFileSync(contractPath, 'utf8');
const page = fs.readFileSync(pagePath, 'utf8');
const packageJson = JSON.parse(fs.readFileSync('package.json', 'utf8'));

assert.match(migration, /CREATE OR REPLACE FUNCTION public\\.update_insurance_claim_financials/i);
assert.match(migration, /CREATE OR REPLACE FUNCTION public\\.transition_insurance_claim_canonical/i);
assert.match(migration, /_amount_paid IS NOT NULL AND _amount_paid IS DISTINCT FROM c\\.amount_paid/i);
assert.match(migration, /Claim cannot be marked paid without a verified insurer settlement/i);
assert.match(migration, /INSERT INTO public\\.insurance_claim_events/i);
assert.match(migration, /assert_patient_facility_context\\(c\\.patient_id\\)/i);
assert.match(migration, /GRANT EXECUTE ON FUNCTION public\\.update_insurance_claim_financials\\(uuid,numeric,numeric,text,text\\) TO authenticated, service_role/i);
assert.match(migration, /GRANT EXECUTE ON FUNCTION public\\.transition_insurance_claim_canonical\\(uuid,text,numeric,numeric,text,text\\) TO authenticated, service_role/i);
assert.match(databaseContract, /SELECT plan\\(12\\)/i);
assert.match(page, /_amount_paid: null/i);
assert.doesNotMatch(page, /aria-label="Paid amount"/);
assert.doesNotMatch(page, /paid: String\\(claim\\.amount_paid/);
assert.doesNotMatch(page, /statuses\\.filter\\(\\(status\\) => status !== claim\\.status\\)/);
assert.equal(packageJson.scripts['test:insurance-claim-settlement-write-boundary'], 'node scripts/insurance-claim-settlement-write-boundary-contract.mjs');

console.log('insurance claim settlement write-boundary source contract passed');
