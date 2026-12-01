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
const workspaceMigration = read('20261013133000_reconcile_operational_workspace_role_resolution.sql');

function functionBody(source, name) {
  const start = source.indexOf('CREATE OR REPLACE FUNCTION public.' + name + '(');
  assert.notEqual(start, -1, 'Missing final function definition: ' + name);
  const marker = source.indexOf('AS $function$', start);
  assert.notEqual(marker, -1, 'Missing function body marker: ' + name);
  const bodyStart = marker + 'AS $function$'.length;
  const bodyEnd = source.indexOf('$function$', bodyStart);
  assert.notEqual(bodyEnd, -1, 'Unterminated function body: ' + name);
  return source.slice(bodyStart, bodyEnd);
}

const emergencyBody = functionBody(emergency, 'create_emergency_case');
assert.ok(emergencyBody.includes('assert_patient_facility_context(_patient_id)'));
assert.ok(emergencyBody.includes('patient_id, facility_id, arrival_mode, triage_priority, chief_complaint'));
assert.ok(emergencyBody.includes("WHEN 'resuscitation' THEN 'critical'"));
assert.ok(emergencyBody.includes("WHEN 'less_urgent' THEN 'moderate'"));
assert.ok(!emergencyBody.includes('patient_id, facility_id, arrival_mode, acuity'));

const theatreBody = functionBody(theatreAndTransfusion, 'create_theatre_case');
assert.ok(theatreBody.includes('assert_patient_facility_context(_patient_id)'));
assert.ok(theatreBody.includes('facility_id,patient_id,encounter_id,procedure_name,surgeon_id,anesthetist_id,scheduled_start,theatre_name'));
assert.ok(theatreAndTransfusion.includes("SET search_path = ''") || theatreAndTransfusion.includes("SET search_path TO ''"));

const transfusionBody = functionBody(theatreAndTransfusion, 'create_transfusion_record');
assert.ok(transfusionBody.includes('assert_patient_facility_context(_patient_id)'));
assert.ok(transfusionBody.includes('facility_id,patient_id,blood_group,component,unit_identifier'));
assert.ok(transfusionBody.includes('pg_catalog.btrim(_blood_product)'));
assert.ok(transfusionBody.includes('_consent_confirmed IS NOT TRUE'));
assert.ok(transfusionBody.includes("status NOT IN('cancelled')"));

const carePlanBody = functionBody(carePlans, 'create_nursing_care_plan');
assert.ok(carePlanBody.includes('assert_patient_facility_context(_patient_id)'));
assert.ok(carePlanBody.includes('patient_id, facility_id, encounter_id, admission_id, problem, goal'));
assert.ok(carePlanBody.includes('interventions, priority, created_by'));
assert.ok(carePlans.includes("SET search_path TO ''") || carePlans.includes("SET search_path = ''"));

const handoverBody = functionBody(handover, 'create_nursing_shift_handover');
assert.ok(handoverBody.includes('assert_patient_facility_context(_patient_id)'));
assert.ok(handoverBody.includes('public.ward_units WHERE id=_ward_id AND facility_id=pf'));
assert.ok(handoverBody.includes('patient_id,facility_id,ward_id,outgoing_officer'));
assert.ok(handover.includes("SET search_path TO ''") || handover.includes("SET search_path = ''"));

const workspaceBody = functionBody(workspaceMigration, 'get_operational_workspace');
const patientFacilityPredicate = "p.status <> 'inactive' AND (v_platform_admin AND v_facility IS NULL OR p.facility_id=v_facility)";
assert.ok(workspaceMigration.includes("SET search_path TO ''"));
assert.ok((workspaceBody.match(new RegExp(patientFacilityPredicate.replace(/[.*+?^${}()|[\\]\\\\]/g, '\\\\for (const table of ['nursing_care_plans','nursing_shift_handovers','emergency_cases','theatre_cases','transfusion_records']) {'), 'g')) ?? []).length >= 5,
  'Nursing care, emergency, handover, theatre and transfusion read branches must all constrain patient facility');
assert.ok(workspaceBody.includes("WHEN public.has_role(auth.uid(), 'system_superuser'::public.app_role) THEN 'system_superuser'"));
assert.ok(workspaceBody.includes("v_platform_admin := v_role IN ('admin','it_admin','system_superuser')"));

for (const table of ['nursing_care_plans','nursing_shift_handovers','emergency_cases','theatre_cases','transfusion_records']) {
  const statement = 'REVOKE INSERT, UPDATE, DELETE ON public.' + table + ' FROM authenticated';
  assert.ok((lockdown + '\n' + finalization).includes(statement), 'Direct authenticated DML must remain revoked for ' + table);
}

console.log('[migration-20260912024500-effective-rpc] PASS: latest clinical RPCs map UI vocabulary to deployed candidate columns, enforce patient-facility context, pin search_path, and retain direct-write revocations.');
