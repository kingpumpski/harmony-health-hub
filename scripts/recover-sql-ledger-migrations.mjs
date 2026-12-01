#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';

const args = process.argv.slice(2);
const valueAfter = (flag, fallback) => {
  const i = args.indexOf(flag);
  return i >= 0 ? args[i + 1] : fallback;
};
const input = valueAfter('--input', 'sql-ledger-report.json');
const output = path.resolve(valueAfter('--output', 'docs/engineering/recovered-sql-ledger'));
const includeAll = args.includes('--all');
const selected = new Set([
  '20260916002251',
  '20260916003113',
]);

const activeMigrations = path.resolve('supabase/migrations');
if (output === activeMigrations || output.startsWith(activeMigrations + path.sep)) {
  throw new Error('Refusing to write recovered ledger SQL into supabase/migrations. Review and promote sources separately.');
}

const raw = fs.readFileSync(input);
const rows = JSON.parse(raw.toString('utf8'));
if (!Array.isArray(rows) || rows.length === 0) throw new Error('Ledger report must be a non-empty JSON array.');

const seen = new Set();
for (const row of rows) {
  if (!row || !/^\d{14}$/.test(row.version) || typeof row.name !== 'string' ||
      !row.name.trim() || !Array.isArray(row.statements) || row.statements.length === 0 ||
      row.statements.some(s => typeof s !== 'string' || !s.trim())) {
    throw new Error('Invalid ledger row or missing SQL statements; no files written.');
  }
  if (seen.has(row.version)) throw new Error(`Duplicate ledger version: ${row.version}`);
  seen.add(row.version);
}
if (selected.size && !includeAll) {
  for (const version of selected) {
    if (!seen.has(version)) throw new Error(`Required recovery version missing: ${version}`);
  }
}

const chosen = rows.filter(row => includeAll || selected.has(row.version));
const NL = String.fromCharCode(10);
const planned = chosen.map(row => {
  const safeName = row.name.replace(/[^a-zA-Z0-9_-]+/g, '_');
  return { row, filename: `${row.version}_${safeName}.sql` };
});
const manifestPath = path.join(output, 'manifest.json');
for (const item of planned) {
  if (fs.existsSync(path.join(output, item.filename))) {
    throw new Error(`Refusing to overwrite existing recovery artifact: ${item.filename}`);
  }
}
if (fs.existsSync(manifestPath)) {
  throw new Error('Refusing to overwrite existing recovery manifest.');
}
fs.mkdirSync(output, { recursive: true });
const manifest = {
  schema_version: 1,
  source_file: path.basename(input),
  source_sha256: createHash('sha256').update(raw).digest('hex'),
  source_record_count: rows.length,
  source_unique_version_count: seen.size,
  export_mode: includeAll ? 'all-ledger-records' : 'initial-missing-baseline-and-imaging-repair',
  warning: 'Recovered SQL evidence only. These files are not active migrations and must not be copied into supabase/migrations without provenance, ordering, and replay review.',
  exports: [],
};
for (const { row, filename } of planned) {
  const sql = row.statements.map(statement => {
    const trimmed = statement.trim();
    return trimmed.endsWith(';') ? trimmed : trimmed + ';';
  }).join(NL + NL) + NL;
  fs.writeFileSync(path.join(output, filename), sql, { flag: 'wx' });
  manifest.exports.push({
    version: row.version,
    name: row.name,
    file: filename,
    statement_count: row.statements.length,
    sql_sha256: createHash('sha256').update(sql).digest('hex'),
  });
}
fs.writeFileSync(path.join(output, 'manifest.json'), JSON.stringify(manifest, null, 2) + NL, { flag: 'wx' });
console.log(`Recovered ${chosen.length} SQL source(s) into ${output}; active migration directory was not modified.`);
