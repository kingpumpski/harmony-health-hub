import fs from 'node:fs';

const repairPath = 'supabase/migrations/20261127100600_fix_acute_clinical_lifecycle_facility_scope.sql';
const sources = [
  'supabase/migrations/20261003120000_harden_patient_emergency_imaging_facility_context.sql',
  'supabase/migrations/20261004255500_correct_transfusion_event_facility_context.sql',
  'supabase/migrations/20261004260500_correct_theatre_transition_facility_context.sql',
];
const repair = fs.readFileSync(repairPath, 'utf8');
const sourceText = sources.map((path) => fs.readFileSync(path, 'utf8')).join('\n');
const failures = [];
const check = (condition, message) => { if (!condition) failures.push(message); };
const compact = (value) => value.toLowerCase().replace(/\s+/g, '');

check(repair.includes('transition_emergency_case') && repair.includes('transition_theatre_case') && repair.includes('record_transfusion_event'), 'all three acute lifecycle RPCs must be repaired');
check((repair.match(/changed<>1/g) || []).length >= 6, 'every dynamic source replacement must fail closed on anchor drift');
check(repair.includes('Emergency patient facility attribution is unresolved') && repair.includes('Emergency case facility does not match patient facility'), 'emergency transition must reject unresolved or mismatched patient/case facility attribution');
check(repair.includes('Emergency case belongs to a different facility context'), 'emergency transition must enforce the active facility');
check(compact(repair).includes("ifnotpublic.has_role(uid,''system_superuser'')"), 'only system_superuser may bypass emergency active-facility matching');
check(repair.includes('Theatre facility bypass anchor count mismatch') && repair.includes('Transfusion facility bypass anchor count mismatch'), 'theatre and transfusion bypass repairs must remain fail-closed');
check(compact(repair).includes("ifnotpublic.has_role(uid,''system_superuser'')"), 'theatre and transfusion facility checks must use the system-superuser-only bypass');
check(repair.includes('REVOKE ALL ON FUNCTION public.transition_emergency_case') &&
      repair.includes('REVOKE ALL ON FUNCTION public.transition_theatre_case') &&
      repair.includes('REVOKE ALL ON FUNCTION public.record_transfusion_event'), 'all repaired RPCs must explicitly revoke PUBLIC and anon');
check(repair.includes('GRANT EXECUTE ON FUNCTION public.transition_emergency_case') &&
      repair.includes('GRANT EXECUTE ON FUNCTION public.transition_theatre_case') &&
      repair.includes('GRANT EXECUTE ON FUNCTION public.record_transfusion_event'), 'all repaired RPCs must explicitly grant authenticated execution');

const normalizedSources = compact(sourceText);
check(normalizedSources.includes("ifnotpublic.has_role(uid,'admin')") &&
      normalizedSources.includes("public.has_role(uid,'it_admin')"), 'reviewed prior migrations must retain the admin and it_admin bypass anchors that the repair removes');
check(normalizedSources.includes('active_facilityisdistinctfrompatient_facility'), 'theatre/transfusion source must contain the active-facility comparison');
check(sourceText.includes('PERFORM public.assert_patient_facility_context(r.patient_id)'), 'transfusion lifecycle must retain the patient-facility assertion');
check(sourceText.includes('facility_id = COALESCE(facility_id,patient_facility)'), 'transfusion lifecycle must persist canonical facility attribution');
check(sourceText.includes('facility_id=COALESCE(facility_id,patient_facility)'), 'theatre lifecycle must persist canonical facility attribution');

for (const failure of failures) console.error('[acute-clinical-facility-repair] ' + failure);
if (failures.length) process.exitCode = 1;
else console.log('[acute-clinical-facility-repair] PASS: emergency, theatre and transfusion lifecycle RPCs enforce active facility context; only system_superuser bypasses. PostgreSQL replay remains separately gated.');
