import fs from 'node:fs';

const sql = fs.readFileSync(
  'supabase/migrations/20261204100000_scope_insurance_claim_reconciliation_context_to_facility.sql',
  'utf8',
);
const required = [
  'CREATE OR REPLACE FUNCTION public.get_insurance_claim_reconciliation_context',
  'NOT v_test_user',
  'public.current_user_has_facility_access(',
  'i.patient_id = c.patient_id',
  'COALESCE(c.facility_id, i.facility_id, p.facility_id)',
  'x.facility_id = COALESCE(c.facility_id, i.facility_id, p.facility_id)',
  'ii.facility_id = i.facility_id',
  'ii.patient_id = c.patient_id',
  "p.status <> 'inactive'",
  'REVOKE ALL ON FUNCTION public.get_insurance_claim_reconciliation_context(uuid[]) FROM PUBLIC, anon',
  'GRANT EXECUTE ON FUNCTION public.get_insurance_claim_reconciliation_context(uuid[]) TO authenticated, service_role',
];
const missing = required.filter((fragment) => !sql.includes(fragment));
if (missing.length) {
  console.error('Insurance claim reconciliation facility contract failed:', missing);
  process.exitCode = 1;
} else {
  console.log('Insurance claim reconciliation facility contract: all source invariants present');
}
