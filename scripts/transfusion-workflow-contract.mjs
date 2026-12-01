import fs from 'node:fs';

const page = fs.readFileSync('src/pages/TransfusionBoard.tsx', 'utf8');
const workspace = fs.readFileSync('supabase/migrations/20261013133000_reconcile_operational_workspace_role_resolution.sql', 'utf8');
const verification = fs.readFileSync('supabase/migrations/20260916210000_nextgen_transfusion_verification_boundary.sql', 'utf8');
const facilityWitnessRepair = fs.readFileSync('supabase/migrations/20261201090000_enforce_same_facility_transfusion_witness.sql', 'utf8');
const databaseContract = fs.readFileSync('supabase/tests/database/transfusion_same_facility_witness_contract.sql', 'utf8');
const failures = [];

function check(condition, message) {
  if (!condition) failures.push(message);
}

check(page.includes('loading={busy}'), 'Transfusion refresh control must use the declared busy state');
check(!page.includes("'planned'"), 'Transfusion UI must not offer the obsolete planned lifecycle state');
check(page.includes("issued: ['running', 'cancelled']") && page.includes("running: ['completed', 'stopped', 'cancelled']"), 'Transfusion UI lifecycle must match the permitted backend transitions');
check(page.includes("completed: [], stopped: [], cancelled: []"), 'Completed, stopped and cancelled transfusions must be terminal in the UI');
check(page.includes("supabase as any).rpc('record_transfusion_event'"), 'Transfusion lifecycle changes must use the server-authoritative RPC');
check(page.includes("supabase as any).rpc('get_transfusion_verification_context'") && page.includes("supabase as any).rpc('verify_transfusion_record'"), 'Transfusion UI must use the protected facility-scoped context and verification RPCs');
check(page.includes('Independent witness (same facility)') && page.includes('Record independent verification'), 'Issued transfusions must expose a same-facility independent witness workflow');
check(page.includes("status !== 'running' || (verificationContexts[r.id]?.compatibility_checked && !!verificationContexts[r.id]?.witnessed_by)"), 'UI must not offer the running transition until independent verification state is confirmed');
check(page.includes('Independent compatibility verification and witness are required before administration.'), 'Worklist must communicate the independent verification requirement');
check(!page.includes(".from('transfusion_records')") && !page.includes('.from("transfusion_records")'), 'Transfusion worklist must not bypass the operational workspace RPC with direct table reads');

const branchStart = workspace.indexOf("ELSIF _module='transfusion' THEN");
const branchEnd = workspace.indexOf("ELSIF _module='insurance' THEN", branchStart);
const branch = branchStart >= 0 && branchEnd > branchStart ? workspace.slice(branchStart, branchEnd) : '';
check(branch.includes('t.status') && branch.includes('t.reaction_observed') && branch.includes('t.reaction_notes'), 'Operational workspace must retain the current transfusion worklist fields');
check(!branch.includes('t.compatibility_checked') && !branch.includes('t.witnessed_by'), 'The operational workspace remains narrow; verification state is retrieved through the separate facility-scoped RPC');

check(verification.includes('public.verify_transfusion_record') && verification.includes('_witnessed_by UUID'), 'Backend independent-witness verification RPC must remain present');
check(verification.includes('_witnessed_by = uid') && verification.includes('Only an issued transfusion can be independently verified'), 'Original verification boundary must retain self-witness and issued-state protections');
check(facilityWitnessRepair.includes('fm.facility_id = v_facility') && facilityWitnessRepair.includes('fm.is_active IS TRUE'), 'Forward repair must enforce active membership at the patient facility for both verifier and witness');
check(facilityWitnessRepair.includes('ur.role IN') && facilityWitnessRepair.includes('_witnessed_by = v_user'), 'Forward repair must restrict witness role and prohibit self-witnessing');
check(facilityWitnessRepair.includes('NEW.witnessed_by = NEW.administered_by') && facilityWitnessRepair.includes('Independent witness must remain eligible clinical staff'), 'Active lifecycle trigger must revalidate witness independence and same-facility eligibility at administration time');
check(facilityWitnessRepair.includes('REVOKE ALL ON FUNCTION public.guard_transfusion_record_integrity() FROM PUBLIC, anon, authenticated'), 'Internal transfusion trigger function must not be client-callable');
check(facilityWitnessRepair.includes('Independent verification has already been recorded and cannot be overwritten'), 'Verification RPC must prevent replacing an existing witness attestation');
check(facilityWitnessRepair.includes('public.get_transfusion_verification_context(_record_id uuid)') && facilityWitnessRepair.includes("'witnesses', v_witnesses"), 'Forward repair must expose witness choices only through the facility-scoped context RPC');
check(facilityWitnessRepair.includes("REVOKE ALL ON FUNCTION public.get_transfusion_verification_context(uuid) FROM PUBLIC, anon") && facilityWitnessRepair.includes('GRANT EXECUTE ON FUNCTION public.get_transfusion_verification_context(uuid) TO authenticated'), 'Witness context RPC must not be executable by anon or PUBLIC');
check(databaseContract.includes("'witness directory is limited to active same-facility clinical users other than the verifier'") && databaseContract.includes('SELECT plan(11)'), 'Database contract must cover facility-scoped witness directory and authorization');
check(verification.includes('REVOKE ALL ON FUNCTION public.verify_transfusion_record(UUID,UUID) FROM PUBLIC,anon') && verification.includes('GRANT EXECUTE ON FUNCTION public.verify_transfusion_record(UUID,UUID) TO authenticated'), 'Verification RPC must remain outside anon/PUBLIC execution');

for (const failure of failures) console.error('[transfusion-workflow] ' + failure);
if (failures.length) process.exitCode = 1;
else console.log('[transfusion-workflow] lifecycle, same-facility witness UI, backend authorization, and verification-state source contracts passed; database replay remains separately gated');
