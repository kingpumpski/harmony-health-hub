import fs from 'node:fs';

const read = (path) => fs.readFileSync(path, 'utf8');
const files = {
  historyCandidate: read('supabase/migrations/20260912021000_attending_patient_history_summary.sql'),
  globalHimsCandidate: read('supabase/migrations/20260912021000_global_hims_operations.sql'),
  maternityRpc: read('supabase/migrations/20260913005500_maternity_workflow_security.sql'),
  auditLockdown: read('supabase/migrations/20260914161000_audit_log_direct_mutation_hardening.sql'),
  configAndClinicalRpc: read('supabase/migrations/20260924232338_inpatient_transfer_movement_integrity.sql'),
  maternityAttribution: read('supabase/migrations/20260930016000_extend_specialty_nursing_pharmacy_ai_facility_attribution.sql'),
  historyFacilityRead: read('supabase/migrations/20261002053306_patient_history_readonly_facility_context.sql'),
  historyGetCompatibility: read('supabase/migrations/20261002132500_patient_hub_read_rpc_get_compatibility.sql'),
  maternityWorkspace: read('supabase/migrations/20261201120000_scope_maternity_and_ai_workspaces_by_facility.sql'),
  settingsUi: read('src/pages/admin/Settings.tsx'),
};
const failures = [];
const check = (condition, message) => { if (!condition) failures.push(message); };

check(files.historyCandidate.includes('CREATE OR REPLACE FUNCTION public.get_attending_patient_history'), 'attending-history candidate must remain a separate read-workflow source');
check(files.globalHimsCandidate.includes('CREATE TABLE IF NOT EXISTS public.facility_configuration') && files.globalHimsCandidate.includes('CREATE TABLE IF NOT EXISTS public.system_audit_log') && files.globalHimsCandidate.includes('CREATE TABLE IF NOT EXISTS public.maternity_episodes'), 'global HIMS candidate must retain its independent configuration, audit and maternity objects');
check(files.globalHimsCandidate.includes('ux_facility_configuration_singleton'), 'facility_configuration singleton model must remain explicit pending a product-level tenant-configuration decision');
check(files.maternityRpc.includes('create_maternity_episode_workflow') && files.maternityRpc.includes('record_maternity_observation_workflow'), 'maternity writes must remain behind the workflow RPCs');
check(files.maternityRpc.includes('REVOKE INSERT, UPDATE, DELETE ON public.maternity_episodes FROM authenticated') && files.maternityRpc.includes('REVOKE INSERT, UPDATE, DELETE ON public.maternity_observations FROM authenticated'), 'maternity tables must remain read-only to authenticated direct Data API clients');
check(files.auditLockdown.includes('REVOKE INSERT, UPDATE, DELETE ON public.system_audit_log FROM authenticated'), 'system audit log must remain append-only through server-owned trigger/RPC paths');
check(files.configAndClinicalRpc.includes('REVOKE INSERT, UPDATE, DELETE ON public.facility_configuration FROM authenticated, anon') && files.configAndClinicalRpc.includes('update_facility_configuration_workflow'), 'facility configuration writes must remain RPC-governed');
check(files.maternityAttribution.includes("'maternity_episodes'") && files.maternityAttribution.includes("'maternity_observations'") && files.maternityAttribution.includes('enforce_extended_facility_lineage') && files.maternityAttribution.includes('facility isolation select'), 'maternity records must receive facility attribution and restrictive facility delete scope');
check(files.historyFacilityRead.includes('assert_patient_facility_read_context') && files.historyFacilityRead.includes('public.get_attending_patient_history(uuid,uuid)'), 'attending history must be rewritten to use the non-mutating patient facility read assertion');
check(files.historyGetCompatibility.includes('ALTER FUNCTION public.get_attending_patient_history(uuid, uuid) STABLE'), 'attending history GET compatibility must preserve its stable volatility declaration');
check(files.maternityWorkspace.includes('p.facility_id = me.facility_id') && files.maternityWorkspace.includes('me.facility_id = v_facility'), 'maternity workspace must require patient/episode facility lineage and active facility scope');
check(files.settingsUi.includes("db.from('facility_configuration').select") && files.settingsUi.includes("rpc('update_facility_configuration_workflow'"), 'admin settings must use the singleton configuration read and protected update RPC');

for (const failure of failures) console.error('[global-hims-attending-history-collision] ' + failure);
if (failures.length) process.exitCode = 1;
else console.log('[global-hims-attending-history-collision] PASS: attending history is facility-scoped/read-only; maternity writes and system audit/config mutations are server-governed; global configuration remains a deliberate singleton.');
