import assert from 'node:assert/strict';
import fs from 'node:fs';

const legacy = fs.readFileSync(
  'supabase/migrations/20260926100000_appointment_ui_workflow_refinement.sql',
  'utf8',
);
const sixArgumentRepair = fs.readFileSync(
  'supabase/migrations/20261001152932_harden_authenticated_clinical_mutation_boundaries.sql',
  'utf8',
);
const repair = fs.readFileSync(
  'supabase/migrations/20261201160000_harden_appointment_update_facility_overload.sql',
  'utf8',
);
const ui = fs.readFileSync('src/pages/Appointments.tsx', 'utf8');

assert.match(legacy, /update_appointment_workflow\([\s\S]*_consultation_type TEXT DEFAULT NULL,[\s\S]*_practitioner_id UUID DEFAULT NULL/i);
assert.match(sixArgumentRepair, /CREATE OR REPLACE FUNCTION public\.update_appointment_workflow\([\s\S]*SET search_path = ''/i);
assert.match(repair, /CREATE OR REPLACE FUNCTION public\.update_appointment_workflow\([\s\S]*_consultation_type text DEFAULT NULL,[\s\S]*_practitioner_id uuid DEFAULT NULL/i);
assert.match(repair, /SET search_path = ''/);
assert.match(repair, /public\.hms_current_user_is_test_user\(\)/);
assert.match(repair, /public\.hms_test_facility_id\(\)/);
assert.match(repair, /TEST-0001 isolation applies before administrator exceptions/);
assert.match(repair, /result\.facility_id IS DISTINCT FROM v_patient_facility/);
assert.match(repair, /v_patient_facility IS DISTINCT FROM v_facility/);
assert.match(repair, /result\.attending_officer_id IS DISTINCT FROM uid/);
assert.match(repair, /REVOKE ALL ON FUNCTION public\.update_appointment_workflow\(uuid,timestamptz,text,text,text,text,text,uuid\) FROM PUBLIC, anon/);
assert.match(repair, /GRANT EXECUTE ON FUNCTION public\.update_appointment_workflow\(uuid,timestamptz,text,text,text,text,text,uuid\) TO authenticated/);
assert.doesNotMatch(ui, /rpc\(['"]update_appointment_workflow['"]/);
console.log('Eight-argument appointment update facility contract passed.');
