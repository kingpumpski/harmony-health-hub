import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { inspectMigrationDirectory } from './migration-inventory.mjs';

const root = process.cwd();
const manifest = JSON.parse(fs.readFileSync(path.join(root, 'docs/engineering/migration-collision-disposition-2026-12-01.json'), 'utf8'));
const inventory = inspectMigrationDirectory(path.join(root, 'supabase/migrations'));
const actual = new Map(inventory.collisions.map(group => [group.version, group.files.slice().sort()]));
const declared = new Map(manifest.dispositions.map(item => [item.version, item]));
assert.equal(declared.size, manifest.dispositions.length, 'Disposition manifest must not repeat a timestamp');
assert.deepEqual([...declared.keys()].sort(), [...actual.keys()].sort(), 'Disposition manifest must cover exactly the active duplicate-version groups');
for (const [version, files] of actual) {
  const item = declared.get(version);
  assert.ok(item, 'Missing disposition for ' + version);
  assert.ok(['ordered_partial_order_review','ordered_acl_review','blocked_schema_and_rls_conflict','blocked_service_order_state_model','blocked_historical_identity_and_divergent_schema'].includes(item.status), 'Unknown disposition for ' + version);
  assert.ok(typeof item.reason === 'string' && item.reason.length >= 30, 'Disposition needs an evidence-based reason for ' + version);
}
assert.equal(manifest.policy.historical_files_immutable, true);
assert.equal(manifest.policy.automatic_renumbering, 'prohibited');
assert.equal(manifest.policy.automatic_deletion, 'prohibited');
assert.equal(manifest.policy.replay_authorized, false);
assert.equal(manifest.policy.gate_must_reject_duplicates, true);
assert.equal(declared.get('20260912024500').status, 'blocked_schema_and_rls_conflict');
assert.equal(declared.get('20260912162000').status, 'blocked_historical_identity_and_divergent_schema');
assert.equal(declared.get('20260912250000').status, 'ordered_acl_review');
assert.equal([...declared.values()].filter(x=>x.status==='ordered_partial_order_review').length, 18);
assert.equal(inventory.collisions.length, 21, 'Unexpected duplicate group count; re-review the disposition manifest');
console.log('[migration-collision-disposition] PASS: all 21 duplicate groups have explicit dispositions; schema/RLS, historical service-order identity/schema and ACL blockers remain protected; no replay is authorized.');
