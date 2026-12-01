import assert from 'node:assert/strict';
import fs from 'node:fs';

const original = fs.readFileSync(
  'supabase/migrations/20260923210000_tighten_insurance_case_mutation_authority.sql',
  'utf8',
);
const earlierRepair = fs.readFileSync(
  'supabase/migrations/20261003111500_harden_insurance_claim_facility_boundaries.sql',
  'utf8',
);
const repair = fs.readFileSync(
  'supabase/migrations/20261201140000_repair_insurance_case_facility_rpc_declaration.sql',
  'utf8',
);

assert.match(original, /DECLARE\s+v public\.insurance_cases;/i);
assert.match(earlierRepair, /replace\(\s*v_definition,\s*'DECLARE v public\.insurance_cases;'/i);
assert.match(repair, /regexp_replace\([\s\S]*DECLARE\[\[:space:\]\]\+v public\[\.\]insurance_cases;/i);
for (const token of [
  'v_patient_id uuid',
  'v_case_facility uuid',
  'v_patient_facility uuid',
  'SELECT ic.patient_id,ic.facility_id INTO v_patient_id,v_case_facility',
  'public.assert_patient_facility_context(v_patient_id)',
  'v_case_facility IS DISTINCT FROM v_patient_facility',
  'ALTER FUNCTION %s SET search_path TO %L',
  'REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon',
  'GRANT EXECUTE ON FUNCTION %s TO authenticated',
  'refusing partial repair',
]) {
  assert(repair.includes(token), 'missing forward repair guard: ' + token);
}
assert.match(repair, /pg_catalog\.strpos\(v_definition, v_guard_anchor\) = 0/);
console.log('Insurance-case facility RPC declaration contract passed.');
