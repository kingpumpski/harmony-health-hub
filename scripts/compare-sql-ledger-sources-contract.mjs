#!/usr/bin/env node
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const script = path.resolve(path.dirname(fileURLToPath(import.meta.url)), 'compare-sql-ledger-sources.mjs');
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'sql-ledger-compare-contract-'));
const migrations = path.join(root, 'migrations');
fs.mkdirSync(migrations);
const put = (name, content) => fs.writeFileSync(path.join(migrations, name), content);
const run = (report, output) => spawnSync(process.execPath, [script, '--input', report, '--migrations', migrations, '--output', output], {
  cwd: root, encoding: 'utf8',
});
const reportFile = (name, rows) => {
  const file = path.join(root, name);
  fs.writeFileSync(file, JSON.stringify(rows));
  return file;
};
try {
  put('20260916002251_canonical_remote_schema.sql', '-- retained comment\nCREATE TABLE public.example (id uuid PRIMARY KEY);\n');
  put('20260916003113_other_suffix.sql', 'SELECT 1;\n');
  put('20261026141055_same_name_different_version.sql', 'SELECT 999;\n');
  put('20261026141057_escape_literal.sql', "SELECT E'plain';\n");
  put('20261026141058_nested_comment.sql', 'SELECT /* outer /* nested */ tail */ 1;\\n');
  put('20261026141060_inpatient_dollar_body.sql', `CREATE OR REPLACE FUNCTION public.inpatient_contract_probe()
RETURNS text
LANGUAGE plpgsql
AS $inpatient$
BEGIN
  -- This comment is part of the function body, not a SQL comment.
  RETURN 'literal -- and /* markers */; still text';
END;
$inpatient$;
`);
  put('20261026141061_untagged_dollar_body.sql', `CREATE OR REPLACE FUNCTION public.inpatient_contract_probe_untagged()
RETURNS text
LANGUAGE sql
AS $
  SELECT 'semi;colon -- literal';
$;
`);

  const rows = [
    { version: '20260916002251', name: 'canonical_remote_schema', statements: ['CREATE TABLE public.example (id uuid PRIMARY KEY)'] },
    { version: '20260916003113', name: 'fix_start_imaging_order_queue_contract', statements: ['SELECT 1;'] },
    { version: '20261026141054', name: 'same_name_different_version', statements: ['SELECT 2'] },
    { version: '20261026141056', name: 'not_in_repository', statements: ['SELECT 3'] },
    { version: '20261026141057', name: 'escape_literal', statements: ["SELECT E'plain';"] },
    { version: '20261026141058', name: 'nested_comment', statements: ['SELECT 1'] },
    { version: '20261026141060', name: 'inpatient_dollar_body', statements: [`CREATE OR REPLACE FUNCTION public.inpatient_contract_probe()
RETURNS text
LANGUAGE plpgsql
AS $inpatient$
BEGIN
  -- This comment is part of the function body, not a SQL comment.
  RETURN 'literal -- and /* markers */; still text';
END;
$inpatient#!/usr/bin/env node
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const script = path.resolve(path.dirname(fileURLToPath(import.meta.url)), 'compare-sql-ledger-sources.mjs');
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'sql-ledger-compare-contract-'));
const migrations = path.join(root, 'migrations');
fs.mkdirSync(migrations);
const put = (name, content) => fs.writeFileSync(path.join(migrations, name), content);
const run = (report, output) => spawnSync(process.execPath, [script, '--input', report, '--migrations', migrations, '--output', output], {
  cwd: root, encoding: 'utf8',
});
const reportFile = (name, rows) => {
  const file = path.join(root, name);
  fs.writeFileSync(file, JSON.stringify(rows));
  return file;
};
try {
  put('20260916002251_canonical_remote_schema.sql', '-- retained comment\nCREATE TABLE public.example (id uuid PRIMARY KEY);\n');
  put('20260916003113_other_suffix.sql', 'SELECT 1;\n');
  put('20261026141055_same_name_different_version.sql', 'SELECT 999;\n');
  put('20261026141057_escape_literal.sql', "SELECT E'plain';\n");
  put('20261026141058_nested_comment.sql', 'SELECT /* outer /* nested */ tail */ 1;\\n');
  put('20261026141060_inpatient_dollar_body.sql', `CREATE OR REPLACE FUNCTION public.inpatient_contract_probe()
RETURNS text
LANGUAGE plpgsql
AS $inpatient$
BEGIN
  -- This comment is part of the function body, not a SQL comment.
  RETURN 'literal -- and /* markers */; still text';
END;
$inpatient$;
`);
  put('20261026141061_untagged_dollar_body.sql', `CREATE OR REPLACE FUNCTION public.inpatient_contract_probe_untagged()
RETURNS text
LANGUAGE sql
AS $
  SELECT 'semi;colon -- literal';
$;
`);

  const rows = [
    { version: '20260916002251', name: 'canonical_remote_schema', statements: ['CREATE TABLE public.example (id uuid PRIMARY KEY)'] },
    { version: '20260916003113', name: 'fix_start_imaging_order_queue_contract', statements: ['SELECT 1;'] },
    { version: '20261026141054', name: 'same_name_different_version', statements: ['SELECT 2'] },
    { version: '20261026141056', name: 'not_in_repository', statements: ['SELECT 3'] },
    { version: '20261026141057', name: 'escape_literal', statements: ["SELECT E'plain';"] },
] },
    { version: '20261026141061', name: 'untagged_dollar_body', statements: [`CREATE OR REPLACE FUNCTION public.inpatient_contract_probe_untagged()
RETURNS text
LANGUAGE sql
AS $
  SELECT 'semi;colon -- literal';
$`] },
  ];
  const report = reportFile('ledger.json', rows);
  const output = path.join(root, 'comparison.json');
  let result = run(report, output);
  assert.equal(result.status, 0, result.stderr);
  const actual = JSON.parse(fs.readFileSync(output, 'utf8'));
  assert.equal(actual.counts.ledger_records, 8);
  assert.equal(actual.counts.local_versioned_sql_files, 7);
  assert.equal(actual.entries[0].identity_status, 'exact-version-and-name-candidate');
  assert.equal(actual.entries[0].body_status, 'normalized-sql-match');
  assert.equal(actual.entries[1].identity_status, 'same-version-different-name');
  assert.equal(actual.entries[1].body_status, 'normalized-sql-match');
  assert.equal(actual.entries[2].identity_status, 'same-name-different-version');
  assert.equal(actual.entries[2].body_status, 'candidate-sql-differs');
  assert.equal(actual.entries[3].identity_status, 'no-filename-candidate');
  assert.equal(actual.entries[4].body_status, 'normalized-sql-match');
  assert.equal(actual.entries[5].body_status, 'normalized-sql-match');
  assert.equal(actual.entries[6].body_status, 'normalized-sql-match');
  assert.equal(actual.entries[7].body_status, 'normalized-sql-match');
  assert.equal(fs.existsSync(output.replace(/\.json$/i, '.md')), true);

  const collisionOutput = path.join(root, 'existing-report.json');
  fs.writeFileSync(collisionOutput, 'preserve');
  result = run(report, collisionOutput);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /Refusing to overwrite an existing comparison report/);
  assert.equal(fs.readFileSync(collisionOutput, 'utf8'), 'preserve');

  const duplicate = reportFile('duplicate.json', [rows[0], rows[0]]);
  result = run(duplicate, path.join(root, 'duplicate-output.json'));
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /Duplicate ledger version/);

  put('20261026141059_unterminated_literal.sql', "SELECT E'not\\'closed;\n");
  const unterminatedOutput = path.join(root, 'unterminated-output.json');
  result = run(report, unterminatedOutput);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /Unterminated SQL quoted token/);
  assert.equal(fs.existsSync(unterminatedOutput), false);

  const malformed = reportFile('malformed.json', [{ ...rows[0], statements: [] }]);
  result = run(malformed, path.join(root, 'malformed-output.json'));
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /Malformed ledger row/);

  console.log('SQL ledger comparison contract passed: identity classifications, normalized body matches, escaped E-string literals, nested comments, tagged and untagged dollar-quoted PL/pgSQL/SQL bodies, unterminated-token rejection, output collision, and malformed ledger input.');
} finally {
  fs.rmSync(root, { recursive: true, force: true });
}
