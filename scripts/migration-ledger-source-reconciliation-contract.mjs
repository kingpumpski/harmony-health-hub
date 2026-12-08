import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync } from 'node:fs';
import path from 'node:path';

const root = process.cwd();
const manifest = JSON.parse(readFileSync(path.join(root, 'docs/engineering/migration-ledger-source-reconciliation-2026-11-27.json'), 'utf8'));
const ledger = JSON.parse(readFileSync(path.join(root, 'supabase/migration-ledger-baseline.json'), 'utf8'));
const migrationDir = path.join(root, 'supabase/migrations');
const files = readdirSync(migrationDir, { withFileTypes: true })
  .filter(entry => entry.isFile() && /^\d{14}_.+\.sql$/.test(entry.name))
  .map(entry => {
    const bytes = readFileSync(path.join(migrationDir, entry.name));
    const blobHeader = Buffer.from(`blob ${bytes.length}\0`);
    const gitBlobSha = createHash('sha1').update(Buffer.concat([blobHeader, bytes])).digest('hex');
    return { name: entry.name, path: `supabase/migrations/${entry.name}`, git_blob_sha: gitBlobSha };
  });
const byVersion = new Map();
const byName = new Map();
for (const file of files) {
  const version = file.name.slice(0, 14);
  const name = file.name.slice(15, -4);
  byVersion.set(version, [...(byVersion.get(version) ?? []), file]);
  byName.set(name, [...(byName.get(name) ?? []), file]);
}

assert.equal(manifest.schema_version, 1, 'unsupported source reconciliation schema');
assert.equal(manifest.hosted_ledger_project_ref, ledger.project_ref, 'manifest project reference must match the saved hosted ledger');
assert.equal(manifest.hosted_ledger_captured_at, ledger.captured_at, 'manifest ledger capture must match');
assert.equal(manifest.entries.length, ledger.migration_count, 'manifest must cover every hosted ledger entry');
assert.match(manifest.repository_latest_version ?? '', /^\d{14}$/, 'source snapshot must pin its repository latest migration version');
const snapshotFiles = files.filter(file => file.name.slice(0, 14) <= manifest.repository_latest_version);
const forwardFiles = files.filter(file => file.name.slice(0, 14) > manifest.repository_latest_version);
assert.equal(snapshotFiles.length, manifest.counts.repository_migration_files, 'captured repository migration file count drifted');
assert.ok(forwardFiles.every(file => file.name.slice(0, 14) > manifest.repository_latest_version),
  'new repository migrations must be strictly forward of the captured source inventory');

const counts = { exact_identity_source_present: 0, version_present_name_mismatch: 0, version_absent: 0, same_name_candidate: 0, no_same_name_candidate: 0 };
for (let index = 0; index < ledger.migrations.length; index += 1) {
  const applied = ledger.migrations[index];
  const row = manifest.entries[index];
  assert.equal(row.version, applied.version, `ledger version drift at index ${index}`);
  assert.equal(row.name, applied.name, `ledger name drift at index ${index}`);
  const sameVersion = byVersion.get(applied.version) ?? [];
  const sameName = byName.get(applied.name) ?? [];
  const exact = sameVersion.find(file => file.name === `${applied.version}_${applied.name}.sql`);
  const status = exact ? 'exact_identity_source_present' : sameVersion.length ? 'version_present_name_mismatch' : 'version_absent';
  assert.equal(row.status, status, `source status drift for ${applied.version}`);
  assert.deepEqual(row.same_version_files.map(file => ({ path: file.path, git_blob_sha: file.git_blob_sha })),
    sameVersion.map(file => ({ path: file.path, git_blob_sha: file.git_blob_sha })), `same-version file inventory drift for ${applied.version}`);
  assert.deepEqual(row.same_name_candidates.map(file => ({ path: file.path, git_blob_sha: file.git_blob_sha })),
    sameName.map(file => ({ path: file.path, git_blob_sha: file.git_blob_sha })), `same-name candidate inventory drift for ${applied.version}`);
  for (const recorded of [...row.same_version_files, ...row.same_name_candidates]) {
    const local = files.find(file => file.path === recorded.path);
    assert.ok(local, `recorded candidate missing: ${recorded.path}`);
    assert.equal(local.git_blob_sha, recorded.git_blob_sha, `Git blob changed: ${recorded.path}`);
  }
  counts[status] += 1;
  if (status === 'version_absent' && sameName.length) counts.same_name_candidate += 1;
  else if (status === 'version_absent') counts.no_same_name_candidate += 1;
}
const expectedCounts = {
  exact_identity_source_present: manifest.counts.exact_identity_sources,
  version_present_name_mismatch: manifest.counts.version_present_name_mismatch,
  version_absent: manifest.counts.hosted_versions_absent_from_repository,
  same_name_candidate: manifest.counts.absent_versions_with_same_name_candidate,
  no_same_name_candidate: manifest.counts.absent_versions_without_same_name_candidate,
};
for (const [key, value] of Object.entries(counts)) assert.equal(value, expectedCounts[key], `count drift: ${key}`);
assert.equal(counts.exact_identity_source_present + counts.version_present_name_mismatch + counts.version_absent, ledger.migration_count);

// Verify recovered hosted SQL evidence remains outside the active migration tree.
const recoveredManifest = JSON.parse(readFileSync(path.join(root, 'docs/engineering/recovered-sql-ledger/manifest.json'), 'utf8'));
assert.equal(recoveredManifest.hosted_project_ref, ledger.project_ref, 'recovered SQL must belong to the captured hosted project');
assert.equal(recoveredManifest.policy.active_migrations_directory_modified, false);
assert.equal(recoveredManifest.policy.hosted_database_modified, false);
assert.equal(recoveredManifest.policy.hosted_migration_ledger_modified, false);
assert.equal(recoveredManifest.policy.replay_authorized, false);
assert.equal(recoveredManifest.policy.promotion_authorized, false);
assert.deepEqual(recoveredManifest.exports.map(item => item.version).sort(), [
  '20260916002251', '20260916003113', '20261001094358', '20261001095001',
  '20261001151540', '20261001151542', '20261001152608', '20261001152610', '20261001152932',
].sort(), 'recovered SQL evidence set must cover the canonical sources and seven body-different hosted identities');
for (const item of recoveredManifest.exports) {
  const absolute = path.resolve(root, item.file);
  const evidenceRoot = path.resolve(root, 'docs/engineering/recovered-sql-ledger') + path.sep;
  assert.ok(absolute.startsWith(evidenceRoot), 'recovered SQL must remain in the evidence directory');
  assert.ok(!absolute.startsWith(migrationDir + path.sep), 'recovered SQL must never enter supabase/migrations');
  const bytes = readFileSync(absolute);
  assert.equal(bytes.length, item.recovered_sql_bytes, 'recovered SQL UTF-8 byte length drift: ' + item.version);
  assert.equal(createHash('sha256').update(bytes).digest('hex'), item.recovered_sql_sha256, 'recovered SQL content hash drift: ' + item.version);
}
const imagingEvidence = recoveredManifest.exports.find(item => item.version === '20260916003113');
assert.ok(imagingEvidence, 'historical imaging source must be present');
const recoveredImaging = readFileSync(path.join(root, imagingEvidence.file), 'utf8');
assert.match(recoveredImaging, /set search_path = public/i, 'historical imaging source must retain its original search_path evidence');
assert.doesNotMatch(recoveredImaging, /current_user_has_facility_access|assert_patient_facility/i, 'historical imaging source must not be mistaken for the later facility-hardened implementation');

const hardenedImagingPath = path.join(root, 'supabase/migrations/20261003120000_harden_patient_emergency_imaging_facility_context.sql');
const hardenedImaging = readFileSync(hardenedImagingPath, 'utf8');
const hardenedStart = hardenedImaging.slice(hardenedImaging.indexOf('CREATE OR REPLACE FUNCTION public.start_imaging_order'), hardenedImaging.indexOf('REVOKE ALL ON FUNCTION public.start_imaging_order'));
assert.ok(hardenedStart.length > 0, 'later facility-hardened imaging start implementation must remain present');
assert.match(hardenedStart, /SECURITY DEFINER SET search_path = ''/i, 'later imaging start must retain an empty search_path');
assert.match(hardenedStart, /assert_patient_facility_context\(o\.patient_id\)/i, 'later imaging start must assert patient facility context');
assert.match(hardenedStart, /o\.facility_id IS DISTINCT FROM/i, 'later imaging start must validate imaging-order facility lineage');
assert.match(hardenedStart, /Imaging service order linkage is invalid/i, 'later imaging start must validate linked service-order lineage');
assert.match(hardenedImaging, /REVOKE ALL ON FUNCTION public\.start_imaging_order\(uuid\) FROM PUBLIC,anon/i, 'later imaging start must deny PUBLIC and anonymous execution');
assert.match(hardenedImaging, /GRANT EXECUTE ON FUNCTION public\.start_imaging_order\(uuid\) TO authenticated/i, 'later imaging start must preserve the authenticated workflow boundary');

console.log(`[migration-ledger-source-reconciliation] PASS: ${counts.exact_identity_source_present} exact source identities, ${counts.version_present_name_mismatch} same-version/name mismatches, ${counts.version_absent} absent hosted versions; candidate matches are not treated as proven deployed SQL.`);
