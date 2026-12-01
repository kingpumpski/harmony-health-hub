import fs from 'node:fs';
import path from 'node:path';
import { inspectMigrationDirectory } from './migration-inventory.mjs';

export function buildMigrationIdentityReport(directory, ref = 'local') {
  const inventory = inspectMigrationDirectory(directory);
  const duplicates = inventory.collisions.map(group => ({
    version: group.version,
    files: group.files.map(file => {
      const entry = inventory.migrations.find(item => item.file === file);
      return { file, sha256: entry.sha256 };
    }),
  }));
  return {
    schema_version: 1,
    ref,
    generated_at: new Date().toISOString(),
    migration_count: inventory.migrations.length,
    invalid_entry_count: inventory.invalidEntries.length,
    duplicate_version_count: duplicates.length,
    duplicate_file_count: duplicates.reduce((sum, group) => sum + group.files.length, 0),
    invalid_entries: inventory.invalidEntries,
    duplicates,
    gate_status: inventory.invalidEntries.length || duplicates.length ? 'blocked' : 'clear',
    note: 'Diagnostic only. Does not rename, delete, reorder, execute, or authorize migrations.',
  };
}

export function renderMarkdown(report) {
  const lines = [
    '# Migration identity diagnostic',
    '',
    `- Ref: ${report.ref}`,
    `- Migration files: ${report.migration_count}`,
    `- Duplicate versions: ${report.duplicate_version_count}`,
    `- Files in duplicate groups: ${report.duplicate_file_count}`,
    `- Invalid entries: ${report.invalid_entry_count}`,
    `- Gate: **${report.gate_status}**`,
    '',
    'This report is diagnostic evidence only. It does not authorize migration replay or history changes.',
    '',
    '## Duplicate version groups',
    '',
  ];
  if (!report.duplicates.length) lines.push('None.');
  for (const group of report.duplicates) {
    lines.push(`### ${group.version}`, '');
    for (const file of group.files) lines.push(`- \`${file.file}\` — SHA-256: \`${file.sha256}\``);
    lines.push('');
  }
  if (report.invalid_entries.length) {
    lines.push('## Invalid entries', '');
    for (const entry of report.invalid_entries) lines.push(`- ${entry}`);
    lines.push('');
  }
  return lines.join('\n') + '\n';
}

if (process.argv[1] && path.resolve(process.argv[1]) === path.resolve(new URL(import.meta.url).pathname)) {
  const migrationDir = path.resolve(process.argv[2] || 'supabase/migrations');
  const outputDir = path.resolve(process.argv[3] || 'artifacts/migration-identity');
  const report = buildMigrationIdentityReport(migrationDir, process.env.GITHUB_SHA || 'local');
  fs.mkdirSync(outputDir, { recursive: true });
  fs.writeFileSync(path.join(outputDir, 'migration-identity-report.json'), JSON.stringify(report, null, 2) + '\n', { flag: 'wx' });
  fs.writeFileSync(path.join(outputDir, 'migration-identity-report.md'), renderMarkdown(report), { flag: 'wx' });
  console.log(`[migration-identity-report] ${report.gate_status}: ${report.duplicate_version_count} duplicate versions across ${report.duplicate_file_count} files; ${report.invalid_entry_count} invalid entries.`);
}
