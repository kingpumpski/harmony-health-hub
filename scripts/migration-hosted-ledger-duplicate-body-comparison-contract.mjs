import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

// Evidence consistency only: this contract does not authorize migration replay or mutate historical files.
const root = process.cwd();
const readJson = (file) => JSON.parse(fs.readFileSync(path.join(root, file), 'utf8'));
const report = readJson('docs/engineering/hosted-ledger-duplicate-version-body-comparison-2026-12-02.json');
const correlation = readJson('docs/engineering/hosted-ledger-duplicate-version-correlation-2026-12-02.json');

assert.equal(report.schema_version, 1);
assert.equal(report.ledger_record_count, 417);
assert.equal(report.candidates_compared, 16);
assert.equal(report.strict_normalized_body_matches, 11);
assert.equal(report.strict_normalized_body_differences, 5);
assert.equal(report.lexical_token_matches, 14);
assert.equal(report.lexical_token_differences, 2);
assert.equal(report.replay_authorized, false);
assert.equal(report.historical_file_mutation, 'prohibited');
assert.match(report.provenance_status, /deployment evidence remains outstanding/);
assert.equal(report.classification_counts.match, 11);
assert.equal(report.classification_counts.formatting_only, 3);
assert.equal(report.classification_counts.material_difference, 2);
assert.equal(report.candidates.length, 16);

const correlationByFile = new Map(
  correlation.same_name_leads.map((item) => [item.candidate_file, item.hosted_ledger_version])
);
const reportByFile = new Map(report.candidates.map((item) => [item.file, item]));
assert.equal(correlationByFile.size, 16, 'Correlation evidence must contain 16 unique same-name candidates');
assert.equal(reportByFile.size, 16, 'Body comparison must contain 16 unique candidate files');

for (const [file, hostedVersion] of correlationByFile) {
  assert.equal(reportByFile.get(file)?.hosted_version, hostedVersion,
    'Body comparison must retain the exact hosted ledger version for ' + file);
}

const departmentQueue = report.findings.find((item) => item.file ===
  '20260930012000_harden_department_queue_multirole.sql');
assert.ok(departmentQueue);
assert.equal(departmentQueue.classification, 'material_difference');
assert.match(departmentQueue.detail, /search_path/);

const pharmacyCatalogue = report.findings.find((item) => item.file ===
  '20261002130000_pharmacy_global_catalogue_facility_stock_and_safety.sql');
assert.ok(pharmacyCatalogue);
assert.equal(pharmacyCatalogue.classification, 'material_difference');
assert.match(pharmacyCatalogue.detail, /DROP FUNCTION IF EXISTS/);

for (const item of report.findings.filter((entry) => entry.classification === 'formatting_only')) {
  assert.match(item.detail, /token streams match/);
}
assert.match(report.comparison_method.diagnostic, /not a PostgreSQL parser/);
assert.match(report.comparison_method.strict, /quoted strings/);

console.log('[migration-hosted-ledger-body-comparison] PASS: all 16 candidate/version pairs and 11/3/2 evidence classifications remain consistent; no replay or historical mutation is authorized.');
