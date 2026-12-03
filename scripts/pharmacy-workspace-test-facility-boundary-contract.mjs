import fs from 'node:fs';
import assert from 'node:assert/strict';

const migration = fs.readFileSync(
  'supabase/migrations/20261203140000_enforce_pharmacy_workspace_test_facility_boundary.sql',
  'utf8',
);

const authGate = migration.indexOf("IF v_uid IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;");
const testCheck = migration.indexOf('v_test_user := public.hms_current_user_is_test_user();');
const roleEvaluation = migration.indexOf("v_admin := public.has_role(v_uid, 'admin');");
assert.ok(authGate >= 0 && testCheck > authGate && roleEvaluation > testCheck,
  'test-user isolation must be evaluated before admin role data scope');

for (const needle of [
  'CREATE OR REPLACE FUNCTION public.get_pharmacy_workspace(_limit integer DEFAULT 200)',
  "SET search_path TO ''",
  'v_test_facility := public.hms_test_facility_id()',
  "RAISE EXCEPTION 'Test mode is active but the TEST-0001 facility is not configured'",
  'v_facility := v_test_facility',
  '((v_admin AND NOT v_test_user) OR (v_facility IS NOT NULL AND p.facility_id = v_facility))',
  '((v_admin AND NOT v_test_user) OR (v_facility IS NOT NULL AND d.facility_id = v_facility))',
  '(v_admin OR v_superuser) AND NOT v_test_user THEN',
  's.facility_id = v_facility',
  'GRANT EXECUTE ON FUNCTION public.get_pharmacy_workspace(integer) TO authenticated, service_role',
]) {
  assert.ok(migration.includes(needle), `Missing pharmacy test-isolation contract: ${needle}`);
}

assert.equal((migration.match(/CREATE OR REPLACE FUNCTION/g) || []).length, 1);
assert.ok(migration.includes("'catalogue', CASE WHEN v_catalogue_manager OR v_admin OR v_pharmacist"),
  'global medication catalogue reference-data behavior is preserved');

console.log('Pharmacy workspace TEST-0001 isolation source contract passed.');
