import assert from 'node:assert/strict';
import fs from 'node:fs';

const ward = fs.readFileSync('supabase/migrations/20260929100000_harden_ward_table_data_api_boundary.sql', 'utf8');
const insurance = fs.readFileSync('supabase/migrations/20260929100000_insurance_company_master_data.sql', 'utf8');
const workspace = fs.readFileSync('supabase/migrations/20260929103000_harden_operational_workspace_search_path.sql', 'utf8');
const catalogue = fs.readFileSync('supabase/migrations/20260929103000_service_catalogue_department_control.sql', 'utf8');

for (const table of ['ward_units', 'ward_beds', 'wards']) {
  assert.ok(ward.includes(`REVOKE ALL ON TABLE public.${table} FROM anon`));
  assert.ok(ward.includes(`REVOKE ALL ON TABLE public.${table} FROM PUBLIC`));
  assert.ok(ward.includes(`REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON TABLE public.${table} FROM authenticated`));
}
assert.doesNotMatch(ward, /CREATE TABLE|ALTER TABLE|CREATE POLICY/i, 'ward privilege migration must remain a narrow privilege boundary');
assert.match(insurance, /CREATE TABLE IF NOT EXISTS public[.]insurance_companies/);
for (const table of ['patients', 'insurance_cases', 'insurance_claims', 'insurance_service_tariffs']) {
  assert.ok(insurance.includes(`ALTER TABLE public.${table} ADD COLUMN IF NOT EXISTS insurance_company_id`));
}
for (const fn of ['list_insurance_companies', 'create_insurance_company', 'update_insurance_company']) {
  assert.ok(insurance.includes(`FUNCTION public.${fn}`));
}
const insuranceAcl = [
  ['list_insurance_companies(boolean)', 'GRANT EXECUTE ON FUNCTION public.list_insurance_companies(boolean) TO authenticated;', 'REVOKE ALL ON FUNCTION public.list_insurance_companies(boolean) FROM PUBLIC,anon;'],
  ['create_insurance_company(text,text,text,text,text,text,text)', 'GRANT EXECUTE ON FUNCTION public.create_insurance_company(text,text,text,text,text,text,text) TO authenticated;', 'REVOKE ALL ON FUNCTION public.create_insurance_company(text,text,text,text,text,text,text) FROM PUBLIC,anon;'],
  ['update_insurance_company(uuid,text,text,text,text,text,text,text,boolean)', 'GRANT EXECUTE ON FUNCTION public.update_insurance_company(uuid,text,text,text,text,text,text,text,boolean) TO authenticated;', 'REVOKE ALL ON FUNCTION public.update_insurance_company(uuid,text,text,text,text,text,text,text,boolean) FROM PUBLIC,anon;'],
];
for (const [signature, grant, revoke] of insuranceAcl) {
  assert.ok(insurance.includes(signature));
  assert.ok(insurance.includes(grant), `authenticated grant missing for ${signature}`);
  assert.ok(insurance.includes(revoke), `PUBLIC/anon revoke missing for ${signature}`);
}
assert.match(workspace, /ALTER FUNCTION public[.]get_operational_workspace[(]text, integer[)][\s]+SET search_path = pg_catalog, public/);
assert.doesNotMatch(workspace, /CREATE OR REPLACE FUNCTION|GRANT |REVOKE /i, 'workspace migration must only pin the existing function search_path');
assert.match(catalogue, /CREATE OR REPLACE FUNCTION public[.]update_service_catalogue_item/);
assert.match(catalogue, /public[.]current_user_has_catalogue_create_permission[(]'create_services'[)]/);
assert.match(catalogue, /existing_department <> actor_department OR target_department <> actor_department/);
assert.match(catalogue, /REVOKE ALL ON FUNCTION public[.]update_service_catalogue_item[\s\S]*?FROM PUBLIC,anon/);
assert.match(catalogue, /GRANT EXECUTE ON FUNCTION public[.]update_service_catalogue_item[\s\S]*?TO authenticated/);
assert.doesNotMatch(catalogue, /CREATE TABLE|ALTER TABLE/i, 'service catalogue RPC migration must not alter the operational workspace function or ward tables');

console.log('20260929100000 and 20260929103000 collision source contracts passed: independent objects, ward DML lockdown, insurance master-data RPC boundary, workspace search_path pinning, and department-scoped service catalogue updates.');
