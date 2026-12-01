import fs from 'node:fs';

const read = (path) => fs.readFileSync(path, 'utf8');
const files = {
  imagingCandidate: read('supabase/migrations/20260912003000_phase2_pharmacy_procedure_imaging_gates.sql'),
  triageCandidate: read('supabase/migrations/20260912003000_phase4_triage.sql'),
  imagingLifecycle: read('supabase/migrations/20260914130000_imaging_lifecycle_server_authority.sql'),
  imagingDml: read('supabase/migrations/20260914140000_clinical_direct_mutation_surface_hardening.sql'),
  triageDml: read('supabase/migrations/20260914170000_clinical_triage_medication_mutation_hardening.sql'),
  triagePriority: read('supabase/migrations/20260928220815_harden_triage_priority_authority.sql'),
  triageDataApi: read('supabase/migrations/20260928224825_harden_triage_table_data_api_boundary.sql'),
  triageVitalParity: read('supabase/migrations/20260929060000_triage_server_vital_requirement_parity.sql'),
  triageOfflineRace: read('supabase/migrations/20260929062000_triage_offline_replay_race_safety.sql'),
  imagingCreateFacility: read('supabase/migrations/20261001102129_harden_admission_and_imaging_facility_context.sql'),
  imagingCompleteFacility: read('supabase/migrations/20261001104701_harden_encounter_submit_imaging_facility_context.sql'),
  imagingStartFacility: read('supabase/migrations/20261003120000_harden_patient_emergency_imaging_facility_context.sql'),
  triageOnlineFacility: read('supabase/migrations/20261004204500_harden_additional_clinical_patient_writes.sql'),
  triageOfflineFacility: read('supabase/migrations/20261004224000_harden_remaining_direct_patient_write_wrappers.sql'),
  triageFacilityTrigger: read('supabase/migrations/20260930015000_extend_clinical_facility_attribution.sql'),
};
const failures = [];
const check = (condition, message) => { if (!condition) failures.push(message); };

check(files.imagingCandidate.includes('CREATE TABLE IF NOT EXISTS public.imaging_orders') && files.imagingCandidate.includes('create_imaging_order_with_payment_gate'), 'imaging/payment candidate must remain distinct from triage persistence');
check(files.triageCandidate.includes('CREATE TABLE IF NOT EXISTS public.triage_assessments'), 'triage candidate must remain a separate feature source');
check(files.imagingDml.includes('REVOKE INSERT ON TABLE public.imaging_orders FROM authenticated') && files.imagingLifecycle.includes('REVOKE UPDATE, DELETE ON TABLE public.imaging_orders FROM authenticated'), 'imaging table writes must remain RPC-governed');
check(files.triageDml.includes('REVOKE INSERT, UPDATE, DELETE ON public.triage_assessments FROM authenticated') && files.triageDataApi.includes('REVOKE ALL ON TABLE public.triage_assessments FROM PUBLIC'), 'triage table direct DML must remain revoked');
check(files.triagePriority.includes("v_priority = 'critical'") && !files.triagePriority.includes('_is_critical BOOLEAN'), 'triage critical state must be derived from server-validated priority, not a client boolean');
check(files.triageVitalParity.includes('triage_assessments_requires_measured_vital') && files.triageVitalParity.includes('systolic IS NOT NULL'), 'database must enforce at least one measured vital');
check(files.triageOfflineRace.includes('ON CONFLICT (id) DO NOTHING') && files.triageOfflineRace.includes('already_recorded'), 'offline triage replay must be idempotent under concurrent retries');
check(files.triageFacilityTrigger.includes("'triage_assessments'") && files.triageFacilityTrigger.includes('Facility lineage mismatch'), 'triage rows must receive parent-patient facility lineage');
check(files.imagingCreateFacility.includes('CREATE OR REPLACE FUNCTION public.create_imaging_order_with_payment_gate') && files.imagingCreateFacility.includes('Patient belongs to a different facility context') && files.imagingCreateFacility.includes('facility_id)'), 'imaging creation must persist facility attribution and reject patient/active-facility mismatch');
check(files.imagingCompleteFacility.includes('CREATE OR REPLACE FUNCTION public.complete_imaging_order') && files.imagingCompleteFacility.includes('public.assert_patient_facility_context(o.patient_id)') && files.imagingCompleteFacility.includes('Imaging order belongs to a different facility context'), 'imaging completion must validate patient and imaging-order facility lineage');
check(files.imagingStartFacility.includes('public.assert_patient_facility_context(o.patient_id)') && files.imagingStartFacility.includes('Imaging order facility does not match patient facility') && files.imagingStartFacility.includes('s.facility_id IS DISTINCT FROM o.facility_id'), 'imaging start must validate patient, imaging-order and linked service-order facility lineage');
check(files.triageOnlineFacility.includes('v_facility := public.assert_patient_facility_context(_patient_id)') && files.triageOnlineFacility.includes('patient_id, facility_id, recorded_by'), 'online triage must assert patient facility and persist it on the assessment');
check(files.triageOfflineFacility.includes('pf:=public.assert_patient_facility_context(_patient_id)') && files.triageOfflineFacility.includes('facility_id,patient_id,recorded_by'), 'offline triage must assert patient facility and persist it on replayed assessments');

for (const failure of failures) console.error('[imaging-triage-collision] ' + failure);
if (failures.length) process.exitCode = 1;
else console.log('[imaging-triage-collision] PASS: imaging and triage are distinct feature tracks; direct writes are closed, lifecycle RPCs enforce facility lineage, triage priority/vital rules are server-enforced, and offline replay is idempotent.');
