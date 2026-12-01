import assert from 'node:assert/strict';
import fs from 'node:fs';

const original = fs.readFileSync(
  'supabase/migrations/20260923143000_emergency_theatre_transfusion_patient_context.sql',
  'utf8',
);
const repair = fs.readFileSync(
  'supabase/migrations/20261201170000_harden_emergency_theatre_transfusion_creation_facility.sql',
  'utf8',
);

for (const fn of ['create_emergency_case','create_theatre_case','create_transfusion_record']) {
  assert.match(original, new RegExp('CREATE OR REPLACE FUNCTION public\\.' + fn, 'i'));
  assert.match(repair, new RegExp('CREATE OR REPLACE FUNCTION public\\.' + fn, 'i'));
}
for (const token of [
  'public.assert_patient_facility_context(_patient_id)',
  'Patient facility attribution is unresolved',
  'patient_id,facility_id',
  'SET search_path = \'\'',
  'REVOKE ALL ON FUNCTION public.create_emergency_case',
  'REVOKE ALL ON FUNCTION public.create_theatre_case',
  'REVOKE ALL ON FUNCTION public.create_transfusion_record',
  'GRANT EXECUTE ON FUNCTION public.create_emergency_case',
  'GRANT EXECUTE ON FUNCTION public.create_theatre_case',
  'GRANT EXECUTE ON FUNCTION public.create_transfusion_record',
]) assert(repair.includes(token), 'missing creation facility guard: ' + token);

assert.match(repair, /v_encounter_facility IS DISTINCT FROM v_patient_facility/);
assert.match(repair, /Encounter facility does not match patient facility/);
assert.match(repair, /COALESCE\(status,'active'\)<>'inactive'/);
assert.match(repair, /_consent_confirmed IS NOT TRUE/);
assert.match(repair, /public\.has_role\(uid,'it_admin'\)/);
assert.match(repair, /public\.has_role\(uid,'midwife'\)/);
assert.match(repair, /WHEN 'resuscitation' THEN 'critical'[\s\S]*WHEN 'less_urgent' THEN 'moderate'/);
assert.match(repair, /arrival_mode, triage_priority, chief_complaint/);
assert.match(repair, /INSERT INTO public\.emergency_cases\(\s*patient_id,\s*facility_id,\s*arrival_mode,\s*triage_priority,/);
assert.doesNotMatch(repair, /INSERT INTO public\.emergency_cases\([^)]*\bacuity\b/);
assert.match(repair, /scheduled_start,theatre_name,urgency,status,created_by/);
assert.match(repair, /_surgeon_id IS NOT NULL AND NOT public\.has_role\(_surgeon_id,'practitioner'\)/);
assert.match(repair, /_anesthetist_id IS NOT NULL AND NOT public\.has_role\(_anesthetist_id,'practitioner'\)/);
assert.match(repair, /'requested',uid/);
assert.match(repair, /public\.has_role\(uid,'specialist_nurse'\)/);
assert.match(repair, /unit identifier are required/);
assert.match(repair, /Blood unit is already assigned to an active transfusion record/);
assert.match(repair, /unit_identifier,\\s*consent_confirmed,status,encounter_id/);

console.log('Emergency, theatre and transfusion creation facility contract passed.');
