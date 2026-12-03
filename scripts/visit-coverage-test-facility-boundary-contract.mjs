import fs from 'node:fs';
import assert from 'node:assert/strict';

const migration = fs.readFileSync(
  'supabase/migrations/20261203130000_enforce_visit_coverage_test_facility_boundary.sql',
  'utf8',
);

assert.ok(migration.includes('CREATE OR REPLACE FUNCTION public.activate_patient_visit_coverage'));
assert.ok(migration.includes('SET search_path TO \'\''));
assert.ok(migration.includes('is_test_user boolean := public.hms_current_user_is_test_user()'));
assert.ok(migration.includes('test_facility := public.hms_test_facility_id()'));
assert.ok(migration.includes('IF is_test_user THEN'));
assert.ok(migration.includes('v_patient_facility IS DISTINCT FROM test_facility'));
assert.ok(migration.includes('v_appointment_facility IS DISTINCT FROM test_facility'));
assert.ok(migration.indexOf('IF is_test_user THEN') < migration.indexOf("IF NOT (public.has_role(uid,'admin') OR public.has_role(uid,'it_admin'))"));
assert.ok(migration.includes("RAISE EXCEPTION 'Test mode is active but the TEST-0001 facility is not configured'"));
assert.ok(migration.includes('ON CONFLICT(patient_id,authorization_date) DO UPDATE'));
assert.ok(migration.includes('REVOKE ALL ON FUNCTION public.activate_patient_visit_coverage'));
assert.ok(migration.includes('GRANT EXECUTE ON FUNCTION public.activate_patient_visit_coverage'));
assert.equal((migration.match(/CREATE OR REPLACE FUNCTION/g) || []).length, 1);

console.log('Visit coverage TEST-0001 isolation source contract passed.');
