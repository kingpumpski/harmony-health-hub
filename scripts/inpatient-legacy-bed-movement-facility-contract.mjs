import assert from 'node:assert/strict';
import fs from 'node:fs';

const original = fs.readFileSync(
  'supabase/migrations/20260929073000_inpatient_facility_boundaries.sql',
  'utf8',
);
const hardening = fs.readFileSync(
  'supabase/migrations/20261201150000_enforce_patient_facility_on_legacy_bed_movement.sql',
  'utf8',
);
const atomicTransfer = fs.readFileSync(
  'supabase/migrations/20261013161739_harden_atomic_inpatient_bed_transfer_facility_boundary.sql',
  'utf8',
);

assert.match(original, /CREATE OR REPLACE FUNCTION public\.transfer_patient_ward_bed_workflow/);
assert.doesNotMatch(original, /v_admission\.facility_id/,
  'The legacy RPC must demonstrate the original missing admission-facility guard');
assert.match(hardening, /v_admission\.facility_id/,
  'The forward repair must add admission-facility validation');
assert.match(original, /v_destination_facility := v_destination\.facility_id/);
assert.match(original, /v_source_facility IS DISTINCT FROM v_destination_facility/);
assert.match(hardening, /pg_catalog\.pg_get_functiondef\(v_signature\)/);
assert.match(hardening, /Admission facility does not match patient facility/);
assert.match(hardening, /Destination bed does not match admission facility/);
assert.match(hardening, /Source bed does not match admission facility/);
assert.match(hardening, /v_destination_facility IS DISTINCT FROM v_admission\.facility_id/);
assert.match(hardening, /v_source_facility IS DISTINCT FROM v_admission\.facility_id/);
assert.match(hardening, /refusing partial repair/);
assert.match(hardening, /ALTER FUNCTION %s SET search_path TO %L/);
assert.match(hardening, /REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon/);
assert.match(hardening, /GRANT EXECUTE ON FUNCTION %s TO authenticated/);
assert.match(atomicTransfer, /v_admission\.facility_id IS DISTINCT FROM v_facility/);
assert.match(atomicTransfer, /v_patient_facility IS DISTINCT FROM v_facility/);
assert.match(atomicTransfer, /v_target_ward\.facility_id IS DISTINCT FROM v_facility/);
console.log('Legacy inpatient bed-movement facility contract passed.');
