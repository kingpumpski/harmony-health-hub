#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';

const args = process.argv.slice(2);
const valueAfter = (flag, fallback) => {
  const i = args.indexOf(flag);
  return i >= 0 && args[i + 1] ? args[i + 1] : fallback;
};
const input = path.resolve(valueAfter('--input', 'sql-ledger-report.json'));
const migrationsDir = path.resolve(valueAfter('--migrations', 'supabase/migrations'));
const output = path.resolve(valueAfter('--output', 'docs/engineering/sql-ledger-source-comparison.json'));
const markdownOutput = output.replace(/\.json$/i, '.md');
if (!/\.json$/i.test(output)) throw new Error('Output path must end in .json so the paired Markdown report path is unambiguous.');
if (fs.existsSync(output) || fs.existsSync(markdownOutput)) {
  throw new Error('Refusing to overwrite an existing comparison report or Markdown summary.');
}
const sha256 = value => createHash('sha256').update(value).digest('hex');
const normalizeName = value => value.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '');

function normalizeSql(source) {
  const s = source.replace(/\r\n?/g, '\n');
  let out = '', i = 0, state = 'normal', dollarTag = '';
  while (i < s.length) {
    const c = s[i], n = s[i + 1];
    // Dollar-quoted bodies are opaque PostgreSQL string literals. Handle this
    // state before quote/comment/whitespace tokenization so body text cannot
    // accidentally change the outer SQL lexer state.
    if (state === 'dollar') {
      if (s.startsWith(dollarTag, i)) { out += dollarTag; i += dollarTag.length; state = 'normal'; }
      else { out += c; i++; }
      continue;
    }
    if (state === 'escape-single') {
      out += c;
      if (c === '\\' && i + 1 < s.length) { out += s[i + 1]; i += 2; continue; }
      if (c === "'") state = 'normal';
      i++; continue;
    }
    if (state === 'single') {
      out += c;
      if (c === "'" && n === "'") { out += n; i += 2; continue; }
      if (c === "'") state = 'normal';
      i++; continue;
    }
    if (state === 'double') {
      out += c;
      if (c === '"' && n === '"') { out += n; i += 2; continue; }
      if (c === '"') state = 'normal';
      i++; continue;
    }
    // Consume quoted identifiers as opaque tokens before applying unquoted
    // SQL case folding. This keeps PostgreSQL's case-sensitive identifier
    // semantics explicit and prevents quoted text from entering the fold path.
    if (c === '"') {
      out += c; i++;
      let closed = false;
      while (i < s.length) {
        const quoted = s[i], next = s[i + 1];
        out += quoted;
        if (quoted === '"' && next === '"') { out += next; i += 2; continue; }
        i++;
        if (quoted === '"') { closed = true; break; }
      }
      if (!closed) throw new Error('Unterminated SQL quoted identifier.');
      continue;
    }
    if (c === "'") {
      const escapeString = /[eE]$/.test(s.slice(0, i)) &&
        (i < 2 || !/[A-Za-z0-9_$]/.test(s[i - 2]));
      out += c;
      state = escapeString ? 'escape-single' : 'single';
      i++;
      continue;
    }
    if (c === '"') { out += c; state = 'double'; i++; continue; }
    if (c === '$') {
      const match = s.slice(i).match(/^\$[A-Za-z_][A-Za-z0-9_]*\$|^\$\$/);
      if (match) { dollarTag = match[0]; out += dollarTag; i += dollarTag.length; state = 'dollar'; continue; }
    }
    if (c === '-' && n === '-') {
      i += 2; while (i < s.length && s[i] !== '\n') i++;
      continue;
    }
    if (c === '/' && n === '*') {
      if (out && !out.endsWith(' ')) out += ' ';
      i += 2; let depth = 1;
      while (i < s.length && depth) {
        if (s[i] === '/' && s[i + 1] === '*') { depth++; i += 2; }
        else if (s[i] === '*' && s[i + 1] === '/') { depth--; i += 2; }
        else i++;
      }
      if (depth) throw new Error('Unterminated SQL block comment encountered.');
      continue;
    }
    if (/\s/.test(c)) {
      if (out && !out.endsWith(' ')) out += ' ';
      i++; continue;
    }
    out += c >= 'A' && c <= 'Z' ? c.toLowerCase() : c; i++;
  }
  if (state !== 'normal') throw new Error(`Unterminated SQL quoted token (state: ${state}).`);
  return out.trim().replace(/\s*;\s*$/, '').trim();
}

function walk(dir) {
  const entries = fs.readdirSync(dir, { withFileTypes: true });
  return entries.flatMap(entry => {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) return walk(full);
    if (!entry.isFile() || !entry.name.endsWith('.sql')) return [];
    const match = entry.name.match(/^(\d{14})_(.+)\.sql$/);
    return match ? [{ version: match[1], name: match[2], path: full, relative_path: path.relative(process.cwd(), full) }] : [];
  });
}

const ledger = JSON.parse(fs.readFileSync(input, 'utf8'));
if (!Array.isArray(ledger) || ledger.length === 0) throw new Error('Input must be a non-empty SQL ledger JSON array.');
const seen = new Set();
for (const row of ledger) {
  if (!row || !/^\d{14}$/.test(row.version) || typeof row.name !== 'string' ||
      !row.name.trim() || !Array.isArray(row.statements) || !row.statements.length ||
      row.statements.some(s => typeof s !== 'string' || !s.trim())) {
    throw new Error('Malformed ledger row; comparison aborted.');
  }
  if (seen.has(row.version)) throw new Error(`Duplicate ledger version: ${row.version}`);
  seen.add(row.version);
}
if (!fs.statSync(migrationsDir).isDirectory()) throw new Error(`Migration directory not found: ${migrationsDir}`);

const local = walk(migrationsDir).map(file => {
  const sql = fs.readFileSync(file.path, 'utf8');
  let normalizedSql = null;
  let normalizationError = null;
  try {
    normalizedSql = normalizeSql(sql);
  } catch (error) {
    normalizationError = error instanceof Error ? error.message : String(error);
  }
  return {
    ...file,
    normalized_name: normalizeName(file.name),
    normalized_sql: normalizedSql,
    normalization_error: normalizationError,
    raw_sha256: sha256(sql),
  };
});
const byVersion = new Map(), byName = new Map();
for (const file of local) {
  if (!byVersion.has(file.version)) byVersion.set(file.version, []);
  byVersion.get(file.version).push(file);
  if (!byName.has(file.normalized_name)) byName.set(file.normalized_name, []);
  byName.get(file.normalized_name).push(file);
}

const entries = ledger.map(row => {
  let source = null;
  let ledgerNormalizationError = null;
  try {
    source = normalizeSql(row.statements.map(statement => statement.trim().replace(/;\\s*$/, '')).join(';\\n') + ';');
  } catch (error) {
    ledgerNormalizationError = error instanceof Error ? error.message : String(error);
  }
  const sourceHash = source === null ? null : sha256(source);
  const normalizedName = normalizeName(row.name);
  const versionCandidates = byVersion.get(row.version) || [];
  const nameCandidates = byName.get(normalizedName) || [];
  const candidateMap = new Map([...versionCandidates, ...nameCandidates].map(file => [file.path, file]));
  const candidates = [...candidateMap.values()].map(file => ({
    version: file.version,
    filename: path.basename(file.path),
    path: file.relative_path,
    same_version: file.version === row.version,
    same_name: file.normalized_name === normalizedName,
    normalized_sql_match: source !== null && file.normalized_sql !== null && file.normalized_sql === source,
    normalized_sql_sha256: file.normalized_sql === null ? null : sha256(file.normalized_sql),
    normalization_error: file.normalization_error,
    raw_git_blob_sha256: null,
    file_sha256: file.raw_sha256,
  }));
  const exact = candidates.filter(c => c.same_version && c.same_name);
  const bodyMatches = candidates.filter(c => c.normalized_sql_match);
  const hasNormalizationError = ledgerNormalizationError !== null ||
    candidates.some(c => c.normalization_error !== null);
  return {
    version: row.version,
    name: row.name,
    statement_count: row.statements.length,
    ledger_normalized_sql_sha256: sourceHash,
    ledger_normalization_error: ledgerNormalizationError,
    identity_status: exact.length ? 'exact-version-and-name-candidate' :
      versionCandidates.length ? 'same-version-different-name' :
      nameCandidates.length ? 'same-name-different-version' : 'no-filename-candidate',
    body_status: bodyMatches.length ? 'normalized-sql-match' :
      hasNormalizationError ? 'normalization-error' :
      candidates.length ? 'candidate-sql-differs' : 'no-candidate-to-compare',
    candidates,
  };
});
const counts = {
  ledger_records: entries.length,
  local_versioned_sql_files: local.length,
  exact_identity_candidates: entries.filter(e => e.identity_status === 'exact-version-and-name-candidate').length,
  same_version_different_name: entries.filter(e => e.identity_status === 'same-version-different-name').length,
  same_name_different_version: entries.filter(e => e.identity_status === 'same-name-different-version').length,
  no_filename_candidate: entries.filter(e => e.identity_status === 'no-filename-candidate').length,
  records_with_normalized_sql_match: entries.filter(e => e.body_status === 'normalized-sql-match').length,
  candidates_with_different_sql: entries.filter(e => e.body_status === 'candidate-sql-differs').length,
  local_files_with_normalization_errors: local.filter(file => file.normalization_error !== null).length,
  ledger_records_with_normalization_errors: entries.filter(e => e.ledger_normalization_error !== null).length,
  candidate_files_with_normalization_errors: [...new Set(entries.flatMap(e => e.candidates.filter(c => c.normalization_error !== null).map(c => c.path)))].length,
};
const result = {
  schema_version: 1,
  generated_at: new Date().toISOString(),
  input_file: path.basename(input),
  input_sha256: sha256(fs.readFileSync(input)),
  migration_directory: path.relative(process.cwd(), migrationsDir),
  counts,
  interpretation: 'Filename identity and normalized SQL equality are separate signals. Normalized SQL equality removes SQL comments, collapses whitespace, and folds ASCII case in unquoted SQL text; quoted strings, quoted identifiers, and dollar-quoted bodies are preserved. Candidate or ledger sources that cannot be tokenized are reported as normalization-error rather than aborting the complete comparison. This is not a PostgreSQL semantic-equivalence proof or proof of deployment provenance.',
  entries,
};
fs.mkdirSync(path.dirname(output), { recursive: true });
fs.writeFileSync(output, JSON.stringify(result, null, 2) + '\n', { flag: 'wx' });
const lines = [
  '# SQL ledger source comparison',
  '',
  `Generated: ${result.generated_at}`,
  `Input SHA-256: ${result.input_sha256}`,
  '',
  '## Summary',
  '',
  '| Measure | Count |',
  '|---|---:|',
  ...Object.entries(counts).map(([key, value]) => `| ${key.replaceAll('_', ' ')} | ${value} |`),
  '',
  '## Interpretation and limitations',
  '',
  result.interpretation,
  '',
  'Each ledger entry contains candidate filename identities and normalized SQL comparison results. A filename match is not treated as a body match. A body match is not treated as proof that the source was the exact file applied to the hosted database.',
  '',
  'The tool is read-only with respect to SQL source files. It writes only the requested JSON and Markdown reports.',
  '',
];
fs.writeFileSync(markdownOutput, lines.join('\n'), { flag: 'wx' });
console.log(`Compared ${entries.length} ledger records with ${local.length} local migration files. Report: ${output}`);
