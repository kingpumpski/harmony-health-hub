import fs from 'node:fs';

const read = (path) => fs.readFileSync(path, 'utf8');
const files = {
  anestheticFoundation: read('supabase/migrations/20260912010000_phase6_anesthetic_assessment_foundation.sql'),
  anestheticHardening: read('supabase/migrations/20260912004500_phase6_anesthetic_hardening.sql'),
  aiProvenance: read('supabase/migrations/20260912010000_phase8_ai_clinical_provenance.sql'),
  aiPolicyRepair: read('supabase/migrations/20260912010500_phase8_ai_provenance_reconciliation.sql'),
  aiSessionIntegrity: read('supabase/migrations/20260912012000_phase8_ai_session_integrity.sql'),
  anestheticDmlLockdown: read('supabase/migrations/20260914173000_clinical_anesthesia_inpatient_direct_mutation_hardening.sql'),
  anestheticPolicyNormalization: read('supabase/migrations/20260917073704_normalize_multiple_permissive_rls_policies.sql'),
  rpcOnlyWorkflow: read('supabase/migrations/20260924232338_inpatient_transfer_movement_integrity.sql'),
  aiFacilityRpc: read('supabase/migrations/20261001102331_harden_patient_clinical_ai_billing_context.sql'),
  aiWorkspaceFacility: read('supabase/migrations/20261201120000_scope_maternity_and_ai_workspaces_by_facility.sql'),
};
const failures = [];
const check = (condition, message) => { if (!condition) failures.push(message); };

check(files.anestheticFoundation.includes('CREATE TABLE IF NOT EXISTS public.anesthetic_assessments'), 'anesthetic foundation must remain idempotent');
check(files.anestheticHardening.includes('ADD COLUMN IF NOT EXISTS assessed_by') && files.anestheticHardening.includes('enforce_anesthetic_clearance_actor'), 'anesthetic actor and clearance hardening must remain in the chain');
check(files.aiProvenance.includes('AND reviewed_by IS NULL OR reviewed_by = auth.uid()'), 'historical AI provenance policy should remain identifiable as the precedence-defective source');
check(files.aiPolicyRepair.includes('(reviewed_by IS NULL OR reviewed_by = auth.uid())'), 'AI provenance follow-up must parenthesize reviewer attribution under owner/admin authorization');
check(files.aiSessionIntegrity.includes("status IN ('draft', 'analysis_requested')") && files.aiSessionIntegrity.includes("review_status = 'not_reviewed'") && files.aiSessionIntegrity.includes('reviewed_by IS NULL'), 'AI direct updates must remain limited to draft/request state without review attribution');
check(files.aiSessionIntegrity.includes('CREATE OR REPLACE FUNCTION public.complete_ai_clinical_session'), 'AI completion must remain behind the provider/provenance workflow RPC');
check(files.anestheticDmlLockdown.includes('REVOKE INSERT, UPDATE, DELETE ON public.anesthetic_assessments FROM authenticated'), 'anesthetic direct DML must be revoked');
check(files.anestheticPolicyNormalization.includes('CREATE POLICY aa_staff_delete ON public.anesthetic_assessments FOR DELETE'), 'later permissive anesthetic delete policy must remain documented as policy metadata, not direct table authority');
check(files.rpcOnlyWorkflow.includes('REVOKE INSERT, UPDATE, DELETE ON public.anesthetic_assessments FROM authenticated, anon') && files.rpcOnlyWorkflow.includes('GRANT SELECT ON public.anesthetic_assessments TO authenticated'), 'later RPC-only migration must reassert anesthetic read-only client grants');
check(files.rpcOnlyWorkflow.includes('REVOKE INSERT, UPDATE, DELETE ON public.ai_clinical_sessions FROM authenticated, anon') && files.rpcOnlyWorkflow.includes('GRANT SELECT ON public.ai_clinical_sessions TO authenticated'), 'AI session direct writes must be revoked from client roles');
check(files.aiFacilityRpc.includes('PERFORM public.assert_patient_facility_context(_patient_id)') && files.aiFacilityRpc.includes('facility_id)'), 'AI session creation RPC must enforce and persist patient facility lineage');
check(files.aiFacilityRpc.includes("SET search_path = ''") && files.aiFacilityRpc.includes('REVOKE ALL ON FUNCTION public.create_ai_clinical_session(uuid,text,jsonb,jsonb) FROM PUBLIC,anon'), 'AI session creation RPC must pin search_path and deny PUBLIC/anon execution');
check(files.aiWorkspaceFacility.includes('s.facility_id IS NOT NULL') && files.aiWorkspaceFacility.includes('p.facility_id=s.facility_id'), 'AI operational workspace must require session/patient facility lineage');

for (const failure of failures) console.error('[ai-clinical-anesthetic-collision] ' + failure);
if (failures.length) process.exitCode = 1;
else console.log('[ai-clinical-anesthetic-collision] PASS: AI reviewer precedence is corrected, AI updates and writes are RPC-governed, anesthetic direct DML is revoked, and facility lineage is reasserted. Historical collision identity remains unresolved.');
