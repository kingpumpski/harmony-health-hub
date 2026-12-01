import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const enterprise = read('supabase/migrations/20260912024500_global_hims_enterprise_operations.sql');
const inpatient = read('supabase/migrations/20260912024500_global_hims_inpatient_emergency_theatre_insurance.sql');
const workspace = read('supabase/migrations/20261013133000_reconcile_operational_workspace_role_resolution.sql');
const manifest = JSON.parse(read('docs/engineering/migration-collision-disposition-2026-12-01.json'));
const disposition = manifest.dispositions.find(item => item.version === '20260912024500');

assert.ok(disposition, 'missing 20260912024500 disposition');
assert.equal(disposition.status, 'blocked_schema_and_rls_conflict');

for (const table of ['nursing_care_plans', 'nursing_shift_handovers', 'emergency_cases', 'theatre_cases', 'transfusion_records']) {
  assert.match(enterprise, new RegExp('CREATE TABLE IF NOT EXISTS public\\.' + table + ' \\('));
  assert.match(inpatient, new RegExp('CREATE TABLE IF NOT EXISTS public\\.' + table + ' \\('));
}

assert.ok(enterprise.includes('CREATE TABLE IF NOT EXISTS public.wards'));
assert.ok(enterprise.includes('CREATE TABLE IF NOT EXISTS public.beds'));
assert.ok(inpatient.includes('CREATE TABLE IF NOT EXISTS public.ward_units'));
assert.ok(inpatient.includes('CREATE TABLE IF NOT EXISTS public.ward_beds'));

for (const token of ['shift_date DATE', 'shift_name TEXT', 'outstanding_tasks TEXT', 'risks_and_alerts TEXT']) {
  assert.ok(enterprise.includes(token), 'enterprise handover signature missing: ' + token);
}
for (const token of ['shift_label TEXT', 'pending_tasks TEXT', 'safety_concerns TEXT', 'ward_id UUID']) {
  assert.ok(inpatient.includes(token), 'inpatient handover signature missing: ' + token);
}
assert.ok(enterprise.includes('triage_priority TEXT'));
assert.ok(inpatient.includes('acuity TEXT'));
assert.ok(enterprise.includes('scheduled_at TIMESTAMPTZ'));
assert.ok(inpatient.includes('scheduled_start TIMESTAMPTZ NOT NULL'));
assert.ok(enterprise.includes('component TEXT NOT NULL'));
assert.ok(inpatient.includes('blood_product TEXT NOT NULL'));

for (const token of ['ward_units', 'ward_beds', 'e.acuity', 't.scheduled_start', 't.blood_product', 'h.shift_label']) {
  assert.ok(workspace.includes(token), 'downstream canonical application contract missing: ' + token);
}
assert.ok(workspace.includes('FROM public.insurance_claims'));

console.log('[clinical-schema-collision] PASS: the duplicate timestamp remains explicitly blocked; both incompatible table signatures and downstream canonical consumers are present.');
