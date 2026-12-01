import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const base = new URL('../supabase/migrations/', import.meta.url);
const read = name => readFileSync(new URL(name, base), 'utf8');
const emergency = read('20261004184500_harden_clinical_creation_facility_context.sql');
const carePlans = read('20261004204500_harden_additional_clinical_patient_writes.sql');
const theatreAndTransfusion = read('20261004223000_harden_direct_clinical_documentation_facility_context.sql');
const handover = read('20261004225000_harden_care_transition_handover_lab_approval.sql');
const lockdown = read('20260912042000_global_hims_direct_write_lockdown.sql');
const finalization = read('20260912250000_reconciliation_finalization.sql');

function functionBody(source, name) {
  const escaped = name.replace(/[.*+?^${}()|[\\]\\\\]/g, '\\\\$&');
  const re = new RegExp('CREATE OR REPLACE FUNCTION public\\\\.' + escaped + '\\\\([\\\\s\\\\S]*?\\\\)\\\\s+RETURNS[\\\\s\\\\S]*?AS (\\$[a-zA-Z_]*\\$)([\\\\s\\\\S]*?)\\\\1', 'i');
  const match = source.match(re);
  assert.ok(match, 'Expected final CREATE OR REPLACE FUNCTION body for public.' + name);
  return match[2];
}

const emergencyBody = functionBody(emergency, 'create_emergency_case');
assert.match(emergencyBody, /assert_patient_facility_context\\(_patient_id\\)/i);
assert.match(emergencyBody, /INSERT INTO public\\.emergency_cases\\s*\\([\\s\\S]*?facility_id[\\s\\S]*?triage_priority/i);
assert.match(emergencyBody, /WHEN 'resuscitation' THEN 'critical'[\\s\\S]*?WHEN 'less_urgent' THEN 'moderate'/i);
assert.doesNotMatch(emergencyBody, /INSERT INTO public\\.emergency_cases\\s*\\([\\s\\S]*?\\bacuity\\b/i);

const theatreBody = functionBody(theatreAndTransfusion, 'create_theatre_case');
assert.match(theatreBody, /assert_patient_facility_context\\(_patient_id\\)/i);
assert.match(theatreBody, /INSERT INTO public\\.theatre_cases\\s*\\(facility_id,patient_id,encounter_id,procedure_name,surgeon_id,anesthetist_id,scheduled_start,theatre_name/i);
assert.match(theatreBody, /SET search_path = ''/i);

const transfusionBody = functionBody(theatreAndTransfusion, 'create_transfusion_record');
assert.match(transfusionBody, /assert_patient_facility_context\\(_patient_id\\)/i);
assert.match(transfusionBody, /INSERT INTO public\\.transfusion_records\\s*\\(facility_id,patient_id,blood_group,component,unit_identifier/i);
assert.match(transfusionBody, /pg_catalog\\.btrim\\(_blood_product\\)/i);
assert.match(transfusionBody, /_consent_confirmed IS NOT TRUE/i);
assert.match(transfusionBody, /unit_identifier[\\s\\S]*?status NOT IN\\('cancelled'\\)/i);

const carePlanBody = functionBody(carePlans, 'create_nursing_care_plan');
assert.match(carePlanBody, /assert_patient_facility_context\\(_patient_id\\)/i);
assert.match(carePlanBody, /INSERT INTO public\\.nursing_care_plans\\s*\\([\\s\\S]*?facility_id[\\s\\S]*?interventions/i);
assert.match(carePlanBody, /SET search_path = ''/i);

const handoverBody = functionBody(handover, 'create_nursing_shift_handover');
assert.match(handoverBody, /assert_patient_facility_context\\(_patient_id\\)/i);
assert.match(handoverBody, /public\\.ward_units WHERE id=_ward_id AND facility_id=pf/i);
assert.match(handoverBody, /INSERT INTO public\\.nursing_shift_handovers\\(patient_id,facility_id,ward_id/i);
assert.match(handoverBody, /SET search_path = ''/i);

for (const table of ['nursing_care_plans','nursing_shift_handovers','emergency_cases','theatre_cases','transfusion_records']) {
  const revoke = new RegExp('REVOKE INSERT, UPDATE, DELETE ON public\\\\.' + table + ' FROM authenticated', 'i');
  assert.ok(revoke.test(lockdown + '\\n' + finalization), 'Direct authenticated DML must remain revoked for ' + table);
}

console.log('[migration-20260912024500-effective-rpc] PASS: latest clinical RPCs map UI vocabulary to deployed candidate columns, enforce patient-facility context, pin search_path, and retain direct-write revocations.');
