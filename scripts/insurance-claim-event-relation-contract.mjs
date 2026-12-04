import fs from 'node:fs';
import assert from 'node:assert/strict';

const migrationPath = 'supabase/migrations/20261204140000_restore_insurance_claim_event_relation.sql';
const contractPath = 'supabase/tests/database/insurance-claim-event-relation-contract.sql';
const migration = fs.readFileSync(migrationPath, 'utf8');
const databaseContract = fs.readFileSync(contractPath, 'utf8');
const packageJson = JSON.parse(fs.readFileSync('package.json', 'utf8'));

assert.match(migration, /CREATE TABLE public\\.insurance_claim_events/i);
assert.match(migration, /claim_id uuid NOT NULL REFERENCES public\\.insurance_claims\\(id\\) ON DELETE CASCADE/i);
assert.match(migration, /event_type text NOT NULL/i);
assert.match(migration, /from_status text/i);
assert.match(migration, /to_status text/i);
assert.match(migration, /actor_id uuid REFERENCES auth\\.users\\(id\\) ON DELETE SET NULL/i);
assert.match(migration, /CREATE INDEX idx_claim_events_claim/i);
assert.match(migration, /ENABLE ROW LEVEL SECURITY/i);
assert.match(migration, /has_facility_access\\(auth\\.uid\\(\\),c\\.facility_id\\)/i);
assert.match(migration, /REVOKE ALL ON TABLE public\\.insurance_claim_events FROM PUBLIC, anon, authenticated/i);
assert.match(migration, /GRANT SELECT ON TABLE public\\.insurance_claim_events TO authenticated/i);
assert.match(migration, /GRANT ALL ON TABLE public\\.insurance_claim_events TO service_role/i);
assert.match(databaseContract, /SELECT plan\\(10\\)/i);
assert.equal(packageJson.scripts['test:insurance-claim-event-relation'], 'node scripts/insurance-claim-event-relation-contract.mjs');

console.log('insurance claim event relation source contract passed');
