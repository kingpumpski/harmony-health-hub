import fs from 'node:fs';
import path from 'node:path';
import { inspectMigrationDirectory, migrationInventoryErrors } from './migration-inventory.mjs';

const errors = migrationInventoryErrors(inspectMigrationDirectory(path.join(process.cwd(), 'supabase/migrations')));
// These existing contracts cover the known operational drift and its access boundaries.
for (const file of [
  'supabase/tests/database/operational_read_schema_contract.sql',
  'supabase/tests/database/laboratory_missing_objects_contract.sql',
  'supabase/tests/database/hr_payroll_record_management_contract.sql',
  'supabase/tests/database/security_access_contract.sql',
  'supabase/tests/database/security_definer_auth_contract.sql',
  'supabase/tests/database/laboratory_panel_access_contract.sql',
  'supabase/tests/database/patient_audit_access_contract.sql',
  'supabase/tests/database/clinical_change_audit_minimization_contract.sql',
  'supabase/tests/database/service_order_rpc_only_write_boundary_contract.sql',
  'supabase/tests/database/nursing_direct_write_access_contract.sql',
  'supabase/tests/database/transfusion_same_facility_witness_contract.sql',
  'supabase/tests/database/acute_clinical_lifecycle_facility_contract.sql',
  'supabase/tests/database/ai_clinical_anesthetic_collision_contract.sql',
  'supabase/tests/database/global_hims_attending_history_collision_contract.sql',
  'supabase/tests/database/imaging_triage_collision_contract.sql',
  'supabase/tests/database/emergency_theatre_transfusion_creation_facility_contract.sql',
  'supabase/tests/database/reports_center_submission_rpc_contract.sql',
  'supabase/tests/database/security-definer-search-path-overrides-contract.sql',
]) {
  if (!fs.existsSync(file) || !fs.readFileSync(file, 'utf8').trim()) errors.push(`Required database contract missing or empty: ${file}`);
}
for (const script of [
  'scripts/migration-ledger-source-reconciliation-contract.mjs',
  'scripts/patient-audit-trigger-minimization-contract.mjs',
  'scripts/clinical-change-audit-minimization-contract.mjs',
  'scripts/service-order-rpc-only-write-boundary-contract.mjs',
  'scripts/security-definer-auth-contract-source.mjs',
  'scripts/emergency-theatre-transfusion-creation-facility-contract.mjs',
  'scripts/acute-clinical-lifecycle-facility-contract.mjs',
  'scripts/ai-clinical-anesthetic-collision-contract.mjs',
  'scripts/global-hims-attending-history-collision-contract.mjs',
  'scripts/imaging-triage-collision-contract.mjs',
  'scripts/reports-center-submission-rpc-contract.mjs',
  'scripts/security-definer-creation-contract.mjs',
  'scripts/security-definer-search-path-overrides-contract.mjs',
  'scripts/migration-20260929100000-29103000-collision-contract.mjs',
  'scripts/migration-20260929203000-collision-contract.mjs',
]) {
  if (!fs.existsSync(script) || !fs.readFileSync(script, 'utf8').trim()) {
    errors.push(`Required migration/security contract script missing or empty: ${script}`);
  }
}
for (const workflow of ['migration-contract.yml', 'supabase-migrations.yml']) {
  const source = fs.readFileSync(path.join('.github/workflows', workflow), 'utf8');
  for (const match of source.matchAll(/\bnode\s+((?:scripts|supabase\/tests)\/[^\s"']+\.mjs)/g)) {
    if (!fs.existsSync(match[1])) errors.push(`${workflow} references missing script ${match[1]}`);
  }
}
const definerSearchPathMigration = 'supabase/migrations/20261205230000_harden_remaining_security_definer_search_paths.sql';
const definerSearchPathContract = 'supabase/tests/database/security-definer-search-path-overrides-contract.sql';
if (fs.existsSync(definerSearchPathMigration)) {
  const sql = fs.readFileSync(definerSearchPathMigration, 'utf8');
  const test = fs.existsSync(definerSearchPathContract) ? fs.readFileSync(definerSearchPathContract, 'utf8') : '';
  if ((sql.match(/ALTER FUNCTION public[.]/g) ?? []).length !== 10) {
    errors.push('Forward SECURITY DEFINER search_path migration must contain exactly ten reviewed ALTER FUNCTION statements');
  }
  if (!test.includes('SELECT plan(10)') || (test.match(/SELECT ok[(]/g) ?? []).length !== 10) {
    errors.push('Forward SECURITY DEFINER search_path database contract must contain ten assertions');
  }
}
for (const error of errors) console.error(`[migration-contract] ${error}`);
if (errors.length) process.exitCode = 1;
else console.log('[migration-contract] migration identities and required contract assets passed; runtime schema parity requires clean replay and live database tests');