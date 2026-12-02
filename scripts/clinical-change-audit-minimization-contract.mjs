import assert from 'node:assert/strict';
import fs from 'node:fs';

const historical = fs.readFileSync('supabase/migrations/20260912162000_clinical_change_audit_hardening.sql', 'utf8');
const repair = fs.readFileSync('supabase/migrations/20261202100000_minimize_clinical_change_audit_payloads.sql', 'utf8');
const pgTap = fs.readFileSync('supabase/tests/database/clinical_change_audit_minimization_contract.sql', 'utf8');

assert.match(historical, /CREATE OR REPLACE FUNCTION public[.]audit_clinical_record_change/);
assert.match(historical, /to_jsonb\(OLD\)/);
assert.match(historical, /to_jsonb\(NEW\)/);
assert.match(historical, /'encounters',[\s\S]*?'insurance_claims'/);
assert.match(repair, /CREATE OR REPLACE FUNCTION public[.]audit_clinical_record_change/);
assert.match(repair, /SECURITY DEFINER[\s\S]*?SET search_path = ''/);
assert.match(repair, /pg_catalog[.]jsonb_each\(pg_catalog[.]to_jsonb\(OLD\)\)/);
assert.match(repair, /pg_catalog[.]jsonb_each\(pg_catalog[.]to_jsonb\(NEW\)\)/);
assert.match(repair, /'changed_fields',[\s\S]*?pg_catalog[.]to_jsonb\(changed\)/);
assert.match(repair, /public[.]record_system_audit\(/);
assert.doesNotMatch(repair, /'old'\s*,|'new'\s*,/i, 'audit payload must not persist old/new clinical row values');
assert.match(repair, /REVOKE ALL ON FUNCTION public[.]audit_clinical_record_change\(\) FROM PUBLIC, anon, authenticated/);
assert.match(pgTap, /SELECT plan\(8\)/);
assert.match(pgTap, /has_function_privilege\('authenticated'/);
assert.match(pgTap, /has_function_privilege\('anon'/);

console.log('[clinical-change-audit-minimization] PASS: clinical audit retains event/actor/changed-field provenance without persisting row snapshots; trigger function remains non-callable directly by client roles.');
