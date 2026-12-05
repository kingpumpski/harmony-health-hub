import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';

const migration = readFileSync('supabase/migrations/20261205230000_harden_remaining_security_definer_search_paths.sql','utf8');
const contract = readFileSync('supabase/tests/database/security-definer-search-path-overrides-contract.sql','utf8');
const signatures = [
  'public.create_ai_report_request(uuid,text)',
  'public.schedule_video_session(uuid,timestamp with time zone,text)',
  'public.transition_fertility_cycle_workflow(uuid,text,text)',
  'public.has_facility_access(uuid,uuid)',
  'public.current_user_has_facility_access(uuid)',
  'public.get_missing_billing_tariffs(uuid)',
  'public.patient_coverage_details(uuid)',
  'public.pay_selected_invoice_items(uuid,uuid[],text,text)',
  'public.update_insurance_claim_financials(uuid,numeric,numeric,text,text)',
  'public.transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text)',
];

for (const signature of signatures) {
  assert.ok(migration.includes(`ALTER FUNCTION ${signature} SET search_path = '';`),
    `Missing forward search_path override for ${signature}`);
  assert.ok(contract.includes(`oid='${signature}'::regprocedure`),
    `Missing database assertion for ${signature}`);
}
assert.ok(migration.trim().endsWith('COMMIT;'), 'Search-path correction migration must terminate cleanly');
assert.ok(contract.includes('SELECT plan(10)'), 'Database contract must declare ten assertions');
assert.equal((contract.match(/SELECT ok\(/g) ?? []).length, 10, 'Expected ten exact-function database assertions');

console.log('Forward SECURITY DEFINER search_path override source contract passed.');
