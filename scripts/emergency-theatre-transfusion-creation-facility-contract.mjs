import assert from 'node:assert/strict';
import fs from 'node:fs';

const emergency = fs.readFileSync(
  'supabase/migrations/20261004184500_harden_clinical_creation_facility_context.sql',
  'utf8',
);
const acute = fs.readFileSync(
  'supabase/migrations/20261004223000_harden_direct_clinical_documentation_facility_context.sql',
  'utf8',
);

const functionSource = (source, name) => {
  const start = source.indexOf('CREATE OR REPLACE FUNCTION public.' + name + '(');
  assert.notEqual(start, -1, name + ' definition must exist in its canonical migration');
  const end = source.indexOf('$function$;', start);
  assert.notEqual(end, -1, name + ' definition must terminate cleanly');
  return source.slice(start, end + '$function$;'.length);
};

const emergencyCreate = functionSource(emergency, 'create_emergency_case');
const theatreCreate = functionSource(acute, 'create_theatre_case');
const transfusionCreate = functionSource(acute, 'create_transfusion_record');

for (const [name, body] of [
  ['create_emergency_case', emergencyCreate],
  ['create_theatre_case', theatreCreate],
  ['create_transfusion_record', transfusionCreate],
]) {
  assert.match(body, /SECURITY DEFINER/);
  assert.match(body, /SET search_path\s*(TO|=)\s*''/);
  assert.match(body, /public\.assert_patient_facility_context\(_patient_id\)/);
}

assert.match(emergencyCreate, /public\.has_role\(uid,'it_admin'\)/);
assert.match(emergencyCreate, /public\.has_role\(uid,'midwife'\)/);
assert.match(emergencyCreate, /triage_priority/);
assert.match(emergencyCreate, /WHEN 'resuscitation' THEN 'critical'[\s\S]*WHEN 'less_urgent' THEN 'moderate'/);
assert.match(emergencyCreate, /patient_id, facility_id, arrival_mode, triage_priority/);

assert.match(theatreCreate, /public\.has_role\(uid,'specialist_nurse'\)/);
assert.match(theatreCreate, /WHERE id=_encounter_id AND facility_id=pf/);
assert.match(theatreCreate, /Assigned surgeon must be a practitioner/);
assert.match(theatreCreate, /Assigned anesthetist must be a practitioner/);
assert.match(theatreCreate, /scheduled_start,theatre_name,urgency,status,created_by/);
assert.match(theatreCreate, /'requested',uid/);

assert.match(transfusionCreate, /public\.has_role\(uid,'midwife'\)/);
assert.match(transfusionCreate, /public\.has_role\(uid,'specialist_nurse'\)/);
assert.match(transfusionCreate, /unit identifier are required/);
assert.match(transfusionCreate, /WHERE id=_encounter_id AND facility_id=pf FOR UPDATE/);
assert.match(transfusionCreate, /Blood unit is already assigned to an active transfusion record/);
assert.match(transfusionCreate, /facility_id,patient_id,blood_group,component,unit_identifier/);

assert.match(acute, /REVOKE ALL ON FUNCTION public\.create_theatre_case/);
assert.match(acute, /REVOKE ALL ON FUNCTION public\.create_transfusion_record/);
assert.match(emergency, /REVOKE EXECUTE ON FUNCTION public\.create_emergency_case[\s\S]*FROM PUBLIC/);

console.log('Canonical emergency, theatre and transfusion creation facility contract passed.');
