import fs from 'node:fs';

const sql = fs.readFileSync(
  'supabase/migrations/20261204110000_enforce_test_facility_scope_in_patient_coverage_details.sql',
  'utf8',
);
const required = [
  'CREATE OR REPLACE FUNCTION public.patient_coverage_details(_patient_id uuid)',
  'PERFORM public.assert_patient_facility_context(_patient_id)',
  'Patient facility attribution is unresolved',
  "public.has_role(uid,'admin'::public.app_role)",
  "public.has_role(uid,'it_admin'::public.app_role)",
  'p.insurance_expiry>=CURRENT_DATE',
  'REVOKE ALL ON FUNCTION public.patient_coverage_details(uuid) FROM PUBLIC, anon',
  'GRANT EXECUTE ON FUNCTION public.patient_coverage_details(uuid) TO authenticated, service_role',
];
const missing = required.filter((fragment) => !sql.includes(fragment));
const assertionPrecedesAdminBypass = /PERFORM public\\.assert_patient_facility_context\\(_patient_id\\);\\s*IF NOT\\s*\\(\\s*public\\.has_role\\(uid,'admin'::public\\.app_role\\)/.test(sql);
if (!assertionPrecedesAdminBypass) missing.push('shared patient facility assertion must precede admin/IT-admin bypass');
if (missing.length) {
  console.error('Patient coverage test-facility contract failed:', missing);
  process.exitCode = 1;
} else {
  console.log('Patient coverage test-facility contract: all source invariants present');
}
