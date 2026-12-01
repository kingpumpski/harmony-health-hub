import fs from 'node:fs';

const page = fs.readFileSync('src/pages/TransfusionBoard.tsx', 'utf8');
const workspace = fs.readFileSync('supabase/migrations/20261013133000_reconcile_operational_workspace_role_resolution.sql', 'utf8');
const verification = fs.readFileSync('supabase/migrations/20260916210000_nextgen_transfusion_verification_boundary.sql', 'utf8');
const failures = [];

function check(condition, message) {
  if (!condition) failures.push(message);
}

check(page.includes('loading={busy}'), 'Transfusion refresh control must use the declared busy state');
check(!page.includes("'planned'"), 'Transfusion UI must not offer the obsolete planned lifecycle state');
check(page.includes("issued: ['running', 'cancelled']") && page.includes("running: ['completed', 'stopped', 'cancelled']"), 'Transfusion UI lifecycle must match the permitted backend transitions');
check(page.includes("completed: [], stopped: [], cancelled: []"), 'Completed, stopped and cancelled transfusions must be terminal in the UI');
check(page.includes("supabase as any).rpc('record_transfusion_event'"), 'Transfusion lifecycle changes must use the server-authoritative RPC');
check(page.includes("supabase as any).rpc('verify_transfusion_record'") === false, 'Do not imply that the UI currently exposes independent-witness verification');
check(page.includes('Independent compatibility verification and witness are required before administration.'), 'Worklist must communicate the independent verification requirement');
check(!page.includes(".from('transfusion_records')") && !page.includes('.from("transfusion_records")'), 'Transfusion worklist must not bypass the operational workspace RPC with direct table reads');

const branchStart = workspace.indexOf("ELSIF _module='transfusion' THEN");
const branchEnd = workspace.indexOf("ELSIF _module='insurance' THEN", branchStart);
const branch = branchStart >= 0 && branchEnd > branchStart ? workspace.slice(branchStart, branchEnd) : '';
check(branch.includes('t.status') && branch.includes('t.reaction_observed') && branch.includes('t.reaction_notes'), 'Operational workspace must retain the current transfusion worklist fields');
check(!branch.includes('t.compatibility_checked') && !branch.includes('t.witnessed_by'), 'Verification state remains an explicitly documented missing projection until a facility-safe read contract is implemented');

check(verification.includes('public.verify_transfusion_record') && verification.includes('_witnessed_by UUID'), 'Backend independent-witness verification RPC must remain present');
check(verification.includes('_witnessed_by = uid') && verification.includes('Only an issued transfusion can be independently verified'), 'Backend must prohibit self-witnessing and restrict verification to issued records');
check(verification.includes('REVOKE ALL ON FUNCTION public.verify_transfusion_record(UUID,UUID) FROM PUBLIC,anon') && verification.includes('GRANT EXECUTE ON FUNCTION public.verify_transfusion_record(UUID,UUID) TO authenticated'), 'Verification RPC must remain outside anon/PUBLIC execution');

for (const failure of failures) console.error('[transfusion-workflow] ' + failure);
if (failures.length) process.exitCode = 1;
else console.log('[transfusion-workflow] lifecycle UI and verification boundary source checks passed; witness UI and verification-state projection remain intentionally unimplemented');
