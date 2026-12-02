import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(path, 'utf8');
const compatibility = read('supabase/migrations/20260912205000_clinical_write_compatibility.sql');
const lockdown = read('supabase/migrations/20260912250000_lab_direct_write_lockdown.sql');
const finalization = read('supabase/migrations/20260912250000_reconciliation_finalization.sql');
const wardLink = read('supabase/migrations/20261127100200_restore_nursing_handover_ward_link.sql');
const nursingLockdown = read('supabase/migrations/20261127103000_lock_nursing_lifecycle_table_writes.sql');
const workflowHardening = read('supabase/migrations/20260929181500_harden_security_definer_workflow_paths_batch3.sql');
const handoverRpc = read('supabase/migrations/20261004225000_harden_care_transition_handover_lab_approval.sql');
const handoverUi = read('src/pages/NursingHandover.tsx');
const clinicalOperations = read('src/pages/ClinicalOperations.tsx');
const clinicalAssist = read('supabase/functions/ai-clinical-assist/index.ts');
const nursingPrivilegeContract = read('supabase/tests/database/nursing_direct_write_access_contract.sql');

for (const grant of [
  'GRANT UPDATE ON public.lab_orders TO authenticated;',
  'GRANT INSERT, UPDATE ON public.lab_results TO authenticated;'
]) assert.ok(compatibility.includes(grant), 'compatibility migration must be recognized: ' + grant);

for (const table of ['lab_orders', 'lab_results']) {
  assert.ok(lockdown.includes('REVOKE INSERT, UPDATE, DELETE ON public.' + table + ' FROM authenticated;'), 'lab lockdown must revoke direct writes on ' + table);
  assert.ok(finalization.includes('REVOKE INSERT, UPDATE, DELETE ON public.' + table + ' FROM authenticated;'), 'finalization must preserve direct-write revocation on ' + table);
}
assert.ok(lockdown.includes('REVOKE UPDATE ON public.lab_orders FROM authenticated;'), 'lab catalogue linkage must not be directly updated');
for (const signature of [
  'public.collect_lab_sample(UUID)',
  'public.enter_lab_result(UUID,TEXT,NUMERIC,TEXT,BOOLEAN)',
  'public.approve_lab_result(UUID)',
  'public.attach_lab_catalogue_to_order(UUID,UUID)'
]) {
  assert.ok(lockdown.includes('REVOKE EXECUTE ON FUNCTION ' + signature + ' FROM anon;'), 'anon execution must be revoked for ' + signature);
  assert.ok(!finalization.includes('GRANT EXECUTE ON FUNCTION ' + signature), 'finalization must not restore anon execution for ' + signature);
}
const writeProtectedTables = [
  'emergency_cases','theatre_cases','transfusion_records','insurance_claims',
  'nursing_care_plans','nursing_shift_handovers','ward_units','ward_beds',
  'medication_administrations','prescriptions'
];
for (const table of writeProtectedTables) {
  assert.ok(finalization.includes('REVOKE INSERT, UPDATE, DELETE ON public.' + table + ' FROM authenticated;'), 'finalization must revoke direct writes on ' + table);
}
assert.ok(finalization.includes('GRANT SELECT ON public.lab_orders, public.lab_results TO authenticated;'), 'lab clinical read access must be preserved explicitly');
assert.ok(finalization.includes('GRANT SELECT ON public.emergency_cases, public.theatre_cases, public.transfusion_records,'), 'HIMS clinical read access must be preserved explicitly');
assert.doesNotMatch(lockdown + '\n' + finalization, /GRANT\s+(?:INSERT|UPDATE|DELETE|ALL)\b/i, 'neither colliding migration may restore direct write grants');
assert.doesNotMatch(lockdown + '\n' + finalization, /CREATE\s+POLICY|DROP\s+POLICY|ENABLE\s+ROW\s+LEVEL\s+SECURITY/i, 'ACL pair must not silently alter RLS policy semantics');

// The later forward repair closes remaining nursing API-role ACL exposure.
// It must stay after the schema repair that restores the handover RPC's ward link.
assert.ok(wardLink.includes('ADD COLUMN IF NOT EXISTS ward_id uuid'), 'ward-link schema prerequisite must add the nullable ward_id');
assert.ok(wardLink.includes('REFERENCES public.ward_units(id)') && wardLink.includes('ON DELETE SET NULL'), 'ward-link FK must preserve handover history');
assert.ok(nursingLockdown.includes('REVOKE ALL ON TABLE public.nursing_shift_handovers FROM PUBLIC, anon;'));
assert.ok(nursingLockdown.includes('REVOKE ALL ON TABLE public.nursing_shift_handovers FROM authenticated;'));
assert.ok(nursingLockdown.includes('REVOKE ALL ON TABLE public.nursing_care_plans FROM PUBLIC, anon;'));
assert.ok(nursingLockdown.includes('REVOKE ALL ON TABLE public.nursing_care_plans FROM authenticated;'));
assert.ok(nursingLockdown.includes('GRANT SELECT ON TABLE public.nursing_shift_handovers TO authenticated;'));
assert.ok(nursingLockdown.includes('GRANT SELECT ON TABLE public.nursing_care_plans TO authenticated;'));
assert.ok(handoverRpc.includes('public.assert_patient_facility_context(_patient_id)'));
assert.ok(handoverRpc.includes('public.ward_units WHERE id=_ward_id AND facility_id=pf'));
assert.ok(workflowHardening.includes('public.create_nursing_shift_handover(uuid, text, text, text, text, boolean, uuid)'));
assert.ok(workflowHardening.includes('public.create_nursing_care_plan(uuid, text, text, text, text, uuid, uuid)'));
assert.match(handoverUi, /supabase\.rpc\('create_nursing_shift_handover'/);
assert.match(handoverUi, /supabase\.rpc\('acknowledge_nursing_handover'/);
assert.match(clinicalOperations, /supabase\.rpc\('create_nursing_care_plan'/);
for (const [label, source, table] of [
  ['handover page', handoverUi, 'nursing_shift_handovers'],
  ['clinical operations', clinicalOperations, 'nursing_care_plans'],
  ['clinical-assist edge function', clinicalAssist, 'nursing_shift_handovers'],
]) {
  const directMutation = new RegExp("\\.from\\((?:'|\\\")" + table + "(?:'|\\\")\\)\\s*\\.\\s*(insert|update|upsert|delete)\\b", 'i');
  assert.doesNotMatch(source, directMutation, label + ' must not mutate ' + table + ' directly');
}
assert.match(clinicalAssist, /from\('nursing_shift_handovers'\)\.select\(/, 'clinical-assist only reads handover context');

assert.match(nursingPrivilegeContract, /SELECT\s+plan\(17\)/i,
  'the database privilege contract must retain its complete pgTAP assertion plan');
for (const assertion of [
  "has_table_privilege('authenticated', 'public.nursing_shift_handovers', 'SELECT')",
  "has_table_privilege('authenticated', 'public.nursing_care_plans', 'SELECT')",
  "has_table_privilege('anon', 'public.nursing_shift_handovers', 'SELECT')",
  "has_table_privilege('anon', 'public.nursing_care_plans', 'SELECT')",
  "has_function_privilege('authenticated', 'public.create_nursing_shift_handover",
  "has_function_privilege('anon', 'public.create_nursing_shift_handover",
  "nursing_shift_handovers_ward_id_fkey",
]) assert.ok(nursingPrivilegeContract.includes(assertion),
  'database privilege contract must assert: ' + assertion);
assert.match(nursingPrivilegeContract, /NOT has_table_privilege\('authenticated',[\s\S]*?'INSERT'/i,
  'database contract must assert direct authenticated write denial');
assert.match(nursingPrivilegeContract, /NOT has_table_privilege\('anon',[\s\S]*?'DELETE'/i,
  'database contract must assert anonymous table privilege denial');

for (const privilege of ['TRUNCATE', 'REFERENCES', 'TRIGGER', 'MAINTAIN']) {
  assert.ok(nursingPrivilegeContract.includes("'" + privilege + "'"),
    'database contract must assert elevated table privilege denial: ' + privilege);
}

console.log('[migration-20260912250000-acl] compatibility grants are superseded by sequential revocations; forward nursing ACL repair, ward-link prerequisite, RPC path and caller inventory are pinned; runtime ACL proof awaits disposable PostgreSQL replay.');
