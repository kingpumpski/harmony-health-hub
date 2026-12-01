import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { buildMigrationIdentityReport, renderMarkdown } from './migration-identity-report.mjs';

const root = fs.mkdtempSync(path.join(os.tmpdir(), 'migration-identity-report-'));
try {
  const migrations = path.join(root, 'migrations');
  fs.mkdirSync(migrations);
  fs.writeFileSync(path.join(migrations, '20260101000000_first.sql'), 'SELECT 1;\n');
  fs.writeFileSync(path.join(migrations, '20260101000000_second.sql'), 'SELECT 2;\n');
  fs.writeFileSync(path.join(migrations, '20260102000000_third.sql'), 'SELECT 3;\n');
  fs.writeFileSync(path.join(migrations, 'not-a-migration.txt'), 'ignored?\n');
  const report = buildMigrationIdentityReport(migrations, 'fixture');
  assert.equal(report.migration_count, 3);
  assert.equal(report.duplicate_version_count, 1);
  assert.equal(report.duplicate_file_count, 2);
  assert.equal(report.invalid_entry_count, 1);
  assert.equal(report.gate_status, 'blocked');
  assert.equal(report.duplicates[0].files.length, 2);
  assert.match(report.duplicates[0].files[0].sha256, /^[a-f0-9]{64}$/);
  assert.match(renderMarkdown(report), /20260101000000/);
  assert.match(renderMarkdown(report), /diagnostic evidence only/i);
  fs.unlinkSync(path.join(migrations, '20260101000000_second.sql'));
  fs.unlinkSync(path.join(migrations, 'not-a-migration.txt'));
  const clear = buildMigrationIdentityReport(migrations, 'fixture');
  assert.equal(clear.duplicate_version_count, 0);
  assert.equal(clear.invalid_entry_count, 0);
  assert.equal(clear.gate_status, 'clear');
  console.log('[migration-identity-report] PASS: duplicate grouping, file hashes, invalid entries, markdown, and clear state.');
} finally {
  fs.rmSync(root, { recursive: true, force: true });
}
