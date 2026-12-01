import assert from 'node:assert/strict';
import fs from 'node:fs';

const read = (path) => fs.readFileSync(path, 'utf8');
const migration = read('supabase/migrations/20261201130000_minimize_canteen_patient_order_context.sql');
const facilityRepair = read('supabase/migrations/20261127101000_fix_canteen_patient_order_facility_scope.sql');
const historical = read('supabase/migrations/20260929150000_canteen_dietary_operational_workspace.sql');
const ui = read('src/pages/CanteenMeals.tsx');
const databaseContract = read('supabase/tests/database/canteen_patient_order_context_minimization_contract.sql');

assert.match(migration, /DROP FUNCTION IF EXISTS public\.get_canteen_active_patient_orders\(\)/);
assert.match(migration, /RETURNS TABLE\s*\([\s\S]*?dietary_restrictions TEXT\s*\)/);
assert.match(migration, /v_platform_superuser := public\.has_role\(uid, 'system_superuser'\)/);
assert.match(migration, /v_facility := public\.current_user_facility_id\(\)/);
assert.match(migration, /IF NOT v_platform_superuser AND v_facility IS NULL THEN/);
assert.match(migration, /mo\.facility_id IS NOT NULL/);
assert.match(migration, /p\.facility_id = mo\.facility_id/);
assert.match(migration, /mp\.patient_id = p\.id/);
assert.match(migration, /mp\.facility_id = mo\.facility_id/);
assert.match(migration, /mo\.facility_id = v_facility/);
assert.match(migration, /p\.facility_id = v_facility/);
assert.match(migration, /SET search_path = ''/);
assert.match(migration, /REVOKE ALL ON FUNCTION public\.get_canteen_active_patient_orders\(\) FROM PUBLIC, anon/);
assert.match(migration, /GRANT EXECUTE ON FUNCTION public\.get_canteen_active_patient_orders\(\) TO authenticated/);
assert.doesNotMatch(migration, /chronic_conditions|public\.diagnoses|current_diagnoses|meal_notes/i,
  'replacement RPC must not disclose clinical diagnoses, chronic conditions or free-text meal notes');
assert.match(facilityRepair, /mo\.facility_id = v_facility/);
assert.match(historical, /p\.chronic_conditions/,
  'historical source is preserved as evidence and is not rewritten');
assert.doesNotMatch(ui, /underlying_conditions|current_diagnoses|Underlying conditions|Current diagnoses|Clinical context is displayed/i,
  'canteen UI must not render diagnoses or chronic-condition context');
assert.match(ui, /dietary_restrictions/);
assert.match(ui, /Dietary plan/);
assert.match(databaseContract, /SELECT\\s+plan\\(8\\)/i);
assert.match(databaseContract, /pg_get_function_result/);
assert.match(databaseContract, /has_function_privilege\\('anon'/);
assert.match(databaseContract, /mo\\.facility_id = v_facility/);

console.log('Canteen patient-order minimization contract passed: facility lineage and meal-only disclosure are pinned.');
