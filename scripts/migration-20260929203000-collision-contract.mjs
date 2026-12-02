import assert from 'node:assert/strict';
import fs from 'node:fs';

const roleContext = fs.readFileSync('supabase/migrations/20260929203000_active_dashboard_role_context.sql', 'utf8');
const workspaceBatch = fs.readFileSync('supabase/migrations/20260929203000_harden_security_definer_read_workspace_paths_batch6.sql', 'utf8');
const dashboardBase = fs.readFileSync('supabase/migrations/20260929200000_role_dashboard_kpi_cleanup.sql', 'utf8');
const dashboardRepair = fs.readFileSync('supabase/migrations/20261127100800_harden_active_dashboard_role_search_path.sql', 'utf8');

assert.match(roleContext, /CREATE OR REPLACE FUNCTION public[.]get_role_dashboard_summary_for_role\(_requested_role text DEFAULT NULL\)/);
assert.match(roleContext, /ur[.]role::text = _requested_role/);
assert.match(roleContext, /Requested dashboard role is not assigned to the authenticated user/);
assert.match(roleContext, /REVOKE ALL ON FUNCTION public[.]get_role_dashboard_summary_for_role\(text\) FROM PUBLIC, anon/);
assert.match(roleContext, /GRANT EXECUTE ON FUNCTION public[.]get_role_dashboard_summary_for_role\(text\) TO authenticated/);
assert.match(dashboardBase, /CREATE OR REPLACE FUNCTION public[.]get_role_dashboard_summary\(\)[\s\S]*?RETURNS jsonb[\s\S]*?SECURITY INVOKER/);

const altered = [...workspaceBatch.matchAll(/ALTER FUNCTION public[.]([a-z_]+)\(([^)]*)\)/g)];
assert.equal(altered.length, 14, 'batch 6 must harden the reviewed 14-function workspace set');
const alteredNames = altered.map(x => x[1]);
assert.equal(new Set(alteredNames).size, alteredNames.length, 'batch 6 must not repeat function signatures');
assert.ok(alteredNames.every(name => name.startsWith('get_')), 'batch 6 must remain limited to read/workspace functions');
assert.ok(!alteredNames.includes('get_role_dashboard_summary_for_role'), 'active-role dashboard RPC is not a member of batch 6');
assert.doesNotMatch(workspaceBatch, /CREATE OR REPLACE FUNCTION|GRANT |REVOKE |DROP FUNCTION/i, 'batch 6 must remain search_path-only');

assert.match(dashboardRepair, /to_regprocedure\('public[.]get_role_dashboard_summary_for_role\(text\)'\)/);
assert.match(dashboardRepair, /p[.]prosecdef/);
assert.match(dashboardRepair, /'jsonb'::pg_catalog[.]regtype/);
assert.match(dashboardRepair, /ALTER FUNCTION public[.]get_role_dashboard_summary_for_role\(text\)[\s\S]*?SET search_path TO pg_catalog, public/);
assert.match(dashboardRepair, /REVOKE ALL ON FUNCTION public[.]get_role_dashboard_summary_for_role\(text\) FROM PUBLIC, anon/);
assert.match(dashboardRepair, /GRANT EXECUTE ON FUNCTION public[.]get_role_dashboard_summary_for_role\(text\) TO authenticated/);

console.log('[migration-20260929203000] PASS: active dashboard role RPC and 14-function workspace search_path batch are independent; requested roles are membership-checked and dashboard SECURITY INVOKER/ACL/search_path are reasserted.');
