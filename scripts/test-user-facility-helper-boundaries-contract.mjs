import fs from 'node:fs';
import assert from 'node:assert/strict';

const migration = fs.readFileSync(
  'supabase/migrations/20261203150000_enforce_test_user_facility_helper_boundaries.sql',
  'utf8',
);

const resolverTest = migration.indexOf('WHEN public.hms_current_user_is_test_user() THEN public.hms_test_facility_id()');
const resolverSuperuser = migration.indexOf("WHEN public.has_role((SELECT auth.uid()), 'system_superuser'");
assert.ok(resolverTest >= 0 && resolverTest < resolverSuperuser,
  'current_user_facility_id must bind test identities before system-superuser logic');

const setterTest = migration.indexOf('IF v_test AND _facility_id IS DISTINCT FROM v_test_facility THEN');
const setterSuperuser = migration.indexOf('IF NOT (\n    v_is_superuser');
assert.ok(setterTest >= 0 && setterTest < setterSuperuser,
  'active facility selection must enforce TEST-0001 before role-based authorization');

for (const fn of [
  'get_clinician_imaging_results',
  'get_clinician_lab_results',
  'acknowledge_imaging_result',
  'acknowledge_lab_result',
]) {
  const start = migration.indexOf(`CREATE OR REPLACE FUNCTION public.${fn}`);
  assert.ok(start >= 0, `Missing replacement for ${fn}`);
  const next = migration.indexOf('CREATE OR REPLACE FUNCTION', start + 1);
  const body = migration.slice(start, next < 0 ? migration.length : next);
  assert.ok(body.includes('AND NOT public.hms_current_user_is_test_user()'),
    `${fn} must disable NULL-facility ownership fallback for test identities`);
}

for (const needle of [
  'CREATE OR REPLACE FUNCTION public.has_facility_access(_user_id uuid, _facility_id uuid)',
  'CREATE OR REPLACE FUNCTION public.current_user_has_facility_access(_facility_id uuid)',
  'CREATE OR REPLACE FUNCTION private.current_user_has_facility_data_scope(',
  'IF v_test AND v_test_facility IS NULL THEN',
  'REVOKE ALL ON FUNCTION public.has_facility_access(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role',
  'GRANT EXECUTE ON FUNCTION public.has_facility_access(uuid, uuid) TO service_role',
  'GRANT EXECUTE ON FUNCTION private.current_user_has_facility_data_scope(uuid, text) TO authenticated',
]) assert.ok(migration.includes(needle), `Missing shared facility boundary contract: ${needle}`);

assert.equal((migration.match(/CREATE OR REPLACE FUNCTION/g) || []).length, 9,
  'expected five shared helper replacements, active-facility setter and four clinical-result RPC replacements');

console.log('Shared TEST-0001 facility-helper source contract passed.');
