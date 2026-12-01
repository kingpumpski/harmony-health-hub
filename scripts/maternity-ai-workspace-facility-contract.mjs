import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const migration = readFileSync(new URL('../supabase/migrations/20261201120000_scope_maternity_and_ai_workspaces_by_facility.sql', import.meta.url), 'utf8');
const databaseContract = readFileSync(new URL('../supabase/tests/database/maternity_ai_workspace_facility_contract.sql', import.meta.url), 'utf8');

for (const token of [
  'CREATE OR REPLACE FUNCTION public.get_maternity_workspace(',
  'SET search_path = \'\'',
  'An active facility is required for maternity workspace access',
  'me.facility_id IS NOT NULL',
  'p.facility_id = me.facility_id',
  'me.facility_id = v_facility',
  'JOIN public.maternity_episodes me ON me.id = mo.episode_id',
  'REVOKE ALL ON FUNCTION public.get_maternity_workspace(integer, uuid) FROM PUBLIC, anon',
  'GRANT EXECUTE ON FUNCTION public.get_maternity_workspace(integer, uuid) TO authenticated',
]) {
  assert.ok(migration.includes(token), 'missing maternity facility control: ' + token);
}

assert.match(migration, /pg_catalog\\.pg_get_functiondef\\s*\\(\\s*'public\\.get_operational_workspace\\(text,integer\\)'::regprocedure\\s*\\)/i,
  'AI workspace facility repair must inspect the deployed function definition');

for (const token of [
  'Expected AI workspace query anchor was not found',
  'AI workspace query anchor is ambiguous',
  'AI workspace facility replacement did not produce the expected definition',
  's.facility_id IS NOT NULL',
  'p.facility_id=s.facility_id',
  's.facility_id=v_facility',
  'REVOKE ALL ON FUNCTION public.get_operational_workspace(text, integer) FROM PUBLIC, anon',
  'GRANT EXECUTE ON FUNCTION public.get_operational_workspace(text, integer) TO authenticated',
]) {
  assert.ok(migration.includes(token), 'missing AI operational workspace facility control: ' + token);
}

assert.ok(databaseContract.includes('SELECT plan(5);'));
assert.ok(databaseContract.includes('has_function_privilege'));
console.log('[maternity-ai-workspace-facility] forward migration and database contract passed');
