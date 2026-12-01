#!/usr/bin/env node
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const script = path.resolve(path.dirname(fileURLToPath(import.meta.url)), 'recover-sql-ledger-migrations.mjs');
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'sql-ledger-recovery-contract-'));
const run = (args, cwd = root) => spawnSync(process.execPath, [script, ...args], {
  cwd, encoding: 'utf8',
});
const writeReport = (name, rows) => {
  const file = path.join(root, name);
  fs.writeFileSync(file, JSON.stringify(rows));
  return file;
};
const rows = [
  { version: '20260916002251', name: 'canonical_remote_schema', statements: ['CREATE TABLE public.example (id uuid PRIMARY KEY)'] },
  { version: '20260916003113', name: 'fix_start_imaging_order_queue_contract', statements: ['SELECT 1;'] },
  { version: '20261026141054', name: 'latest_forward_change', statements: ['SELECT 2'] },
];

try {
  const report = writeReport('valid.json', rows);
  const defaultOut = path.join(root, 'default-export');
  let result = run(['--input', report, '--output', defaultOut]);
  assert.equal(result.status, 0, result.stderr);
  const manifest = JSON.parse(fs.readFileSync(path.join(defaultOut, 'manifest.json'), 'utf8'));
  assert.equal(manifest.source_record_count, 3);
  assert.equal(manifest.source_unique_version_count, 3);
  assert.equal(manifest.exports.length, 2);
  assert.match(fs.readFileSync(path.join(defaultOut, '20260916002251_canonical_remote_schema.sql'), 'utf8'), /CREATE TABLE public\.example.*;\n$/s);
  assert.match(fs.readFileSync(path.join(defaultOut, '20260916003113_fix_start_imaging_order_queue_contract.sql'), 'utf8'), /SELECT 1;\n$/);

  const allOut = path.join(root, 'all-export');
  result = run(['--input', report, '--output', allOut, '--all']);
  assert.equal(result.status, 0, result.stderr);
  const allManifest = JSON.parse(fs.readFileSync(path.join(allOut, 'manifest.json'), 'utf8'));
  assert.equal(allManifest.exports.length, 3);

  const duplicateReport = writeReport('duplicate.json', [rows[0], rows[0]]);
  result = run(['--input', duplicateReport, '--output', path.join(root, 'duplicate-out')]);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /Duplicate ledger version/);
  assert.equal(fs.existsSync(path.join(root, 'duplicate-out')), false);

  const malformedReport = writeReport('malformed.json', [{ ...rows[0], statements: ['  '] }, rows[1]]);
  result = run(['--input', malformedReport, '--output', path.join(root, 'malformed-out')]);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /Invalid ledger row/);
  assert.equal(fs.existsSync(path.join(root, 'malformed-out')), false);

  const activeRepo = path.join(root, 'active-repo');
  fs.mkdirSync(path.join(activeRepo, 'supabase', 'migrations'), { recursive: true });
  result = run(['--input', report, '--output', path.join(activeRepo, 'supabase', 'migrations')], activeRepo);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /Refusing to write recovered ledger SQL into supabase\/migrations/);

  const collisionOut = path.join(root, 'collision-out');
  fs.mkdirSync(collisionOut);
  fs.writeFileSync(path.join(collisionOut, '20260916003113_fix_start_imaging_order_queue_contract.sql'), 'preserve me');
  result = run(['--input', report, '--output', collisionOut]);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /Refusing to overwrite existing recovery artifact/);
  assert.equal(fs.existsSync(path.join(collisionOut, '20260916002251_canonical_remote_schema.sql')), false);
  assert.equal(fs.readFileSync(path.join(collisionOut, '20260916003113_fix_start_imaging_order_queue_contract.sql'), 'utf8'), 'preserve me');

  console.log('SQL ledger recovery contract passed: default/all export, statement formatting, duplicate and malformed input rejection, active-directory refusal, and no-overwrite preflight.');
} finally {
  fs.rmSync(root, { recursive: true, force: true });
}
