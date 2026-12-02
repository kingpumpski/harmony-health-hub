import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import path from 'node:path';

const root = process.cwd();
const historical = await readFile(path.join(root, 'supabase/migrations/20260913180000_reports_center_submission_rbac.sql'), 'utf8');
const repair = await readFile(path.join(root, 'supabase/migrations/20261202120000_harden_reports_center_submission_rpc.sql'), 'utf8');

assert.match(historical, /SECURITY DEFINER/i);
assert.match(historical, /SET search_path\s*=\s*public/i);
assert.match(historical, /public\.has_facility_access\(v_user,\s*rs\.facility_id\)/i);
assert.match(historical, /public\.has_role\(v_user,\s*'specialist_nurse'\)/i);

assert.match(repair, /CREATE OR REPLACE FUNCTION public\.mark_report_submissions_submitted\(_submission_ids UUID\[\]\)/i);
assert.match(repair, /RETURNS INTEGER[\s\S]*?SECURITY DEFINER[\s\S]*?SET search_path\s*=\s*''/i);
assert.match(repair, /public\.has_facility_access\(v_user,\s*rs\.facility_id\)/i);
assert.match(repair, /rs\.status IN \('pending', 'overdue'\)/i);
assert.match(repair, /REVOKE ALL ON FUNCTION public\.mark_report_submissions_submitted\(UUID\[\]\) FROM PUBLIC, anon, authenticated/i);
assert.match(repair, /GRANT EXECUTE ON FUNCTION public\.mark_report_submissions_submitted\(UUID\[\]\) TO authenticated/i);
assert.doesNotMatch(repair, /SET search_path\s*=\s*public/i);

console.log('[reports-center-submission-rpc] PASS: forward repair pins SECURITY DEFINER search_path and preserves role, facility, and transition boundaries.');
