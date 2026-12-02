import assert from 'node:assert/strict';
import fs from 'node:fs';

const ward = fs.readFileSync('supabase/migrations/20260929100000_harden_ward_table_data_api_boundary.sql', 'utf8');
const insurance = fs.readFileSync('supabase/migrations/20260929100000_insurance_company_master_data.sql', 'utf8');
const workspace = fs.readFileSync('supabase/migrations/20260929103000_harden_operational_workspace_search_path.sql', 'utf8');
const catalogue = fs.readFileSync('supabase/migrations/20260929103000_service_catalogue_department_control.sql', 'utf8');

for (const table of ['ward_units', 'ward_beds', 'wards']) {
  assert.match(ward, new RegExp('REVOKE ALL ON TABLE public\\\\.' + table + ' FROM anon'));
  assert.match(ward, new RegExp('REVOKE ALL ON TABLE public\\\\.' + table + ' FROM PUBLIC'));
  assert.match(ward, new RegExp('REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON TABLE public\\\\.' + table + ' FROM authenticated'));
}
assert.doesNotMatch(ward, /CREATE TABLE|ALTER TABLE|CREATE POLICY/i, 'ward privilege migration must remain a narrow privilege boundary');
assert.match(insurance, /CREATE TABLE IF NOT EXISTS public[.]insurance_companies/);
assert.match(insurance, /ALTER TABLE public[.]patients ADD COLUMN IF NOT EXISTS insurance_company_id/);
assert.match(insurance, /ALTER TABLE public[.]insurance_cases ADD COLUMN IF NOT EXISTS insurance_company_id/);
assert.match(insurance, /ALTER TABLE public[.]insurance_claims ADD COLUMN IF NOT EXISTS insurance_company_id/);
assert.match(insurance, /ALTER TABLE public[.]insurance_service_tariffs ADD COLUMN IF NOT EXISTS insurance_company_id/);
for (const fn of ['list_insurance_companies', 'create_insurance_company', 'update_insurance_company']) {
  assert.match(insurance, new RegExp('FUNCTION public\\\\.' + fn));
  assert.match(insurance, new RegExp('GRANT EXECUTE ON FUNCTION public\\\\.' + fn + '[\\\\s\\\\S]*?TO authenticated'));
  assert.match(insurance, new RegExp('REVOKE ALL ON FUNCTION public\\\\.' + fn + '[\\\\s\\\\S]*?FROM PUBLIC,anon'));
}
assert.match(workspace, /ALTER FUNCTION public[.]get_operational_workspace\\(text, integer\\)\\s+SET search_path = pg_catalog, public/);
assert.doesNotMatch(workspace, /CREATE OR REPLACE FUNCTION|GRANT |REVOKE /i, 'workspace migration must only pin the existing function search_path');
assert.match(catalogue, /CREATE OR REPLACE FUNCTION public[.]update_service_catalogue_item/);
assert.match(catalogue, /public[.]current_user_has_catalogue_create_permission\\('create_services'\\)/);
assert.match(catalogue, /existing_department <> actor_department OR target_department <> actor_department/);
assert.match(catalogue, /REVOKE ALL ON FUNCTION public[.]update_service_catalogue_item[\\s\\S]*?FROM PUBLIC,anon/);
assert.match(catalogue, /GRANT EXECUTE ON FUNCTION public[.]update_service_catalogue_item[\\s\\S]*?TO authenticated/);
assert.doesNotMatch(catalogue, /CREATE TABLE|ALTER TABLE/i, 'service catalogue RPC migration must not alter the operational workspace function or ward tables');

console.log('20260929100000 and 20260929103000 collision source contracts passed: independent objects, ward DML lockdown, insurance master-data RPC boundary, workspace search_path pinning, and department-scoped service catalogue updates.');
