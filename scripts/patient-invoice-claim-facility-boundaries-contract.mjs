import fs from 'node:fs';
const sql = fs.readFileSync('supabase/migrations/20261203160000_harden_patient_invoice_and_claim_reconciliation_facility_boundaries.sql', 'utf8');
const required = [
  'CREATE OR REPLACE FUNCTION public.get_patient_invoice_summary',
  'public.hms_current_user_is_test_user()', 'public.hms_test_facility_id()',
  'v_patient_facility IS DISTINCT FROM v_test_facility',
  'ORDER BY (p.user_id = v_uid) DESC',
  'CREATE OR REPLACE FUNCTION public.reconcile_insurance_claim_to_invoice',
  'public.assert_patient_facility_context(c.patient_id)', 'FOR UPDATE', 'FOR SHARE',
  'v_invoice_facility IS DISTINCT FROM v_facility',
  'v_invoice_patient IS DISTINCT FROM c.patient_id',
  'c.facility_id IS DISTINCT FROM v_facility', 'x.facility_id = v_facility',
  'REVOKE ALL ON FUNCTION public.get_patient_invoice_summary(integer) FROM PUBLIC, anon',
  'GRANT EXECUTE ON FUNCTION public.get_patient_invoice_summary(integer) TO authenticated',
  'REVOKE ALL ON FUNCTION public.reconcile_insurance_claim_to_invoice(uuid) FROM PUBLIC, anon',
  'GRANT EXECUTE ON FUNCTION public.reconcile_insurance_claim_to_invoice(uuid) TO authenticated',
];
const missing = required.filter((fragment) => !sql.includes(fragment));
if (missing.length) { console.error('Patient invoice and claim facility contract failed:', missing); process.exitCode = 1; }
else console.log('Patient invoice and claim facility contract: all source invariants present');
