import fs from 'node:fs';
const sql=fs.readFileSync('supabase/migrations/20261203170000_scope_missing_billing_tariff_worklist_to_facility.sql','utf8');
const required=[
 'CREATE OR REPLACE FUNCTION public.get_missing_billing_tariffs',
 'public.current_user_has_facility_access(i.facility_id)',
 'i.facility_id IS NOT NULL',
 'p.facility_id IS NOT DISTINCT FROM i.facility_id',
 '_patient_id IS NULL OR i.patient_id = _patient_id',
 "i.status IN ('pending','partially_paid')",
 "SET search_path TO 'pg_catalog, public'",
 'REVOKE ALL ON FUNCTION public.get_missing_billing_tariffs(uuid) FROM PUBLIC, anon',
 'GRANT EXECUTE ON FUNCTION public.get_missing_billing_tariffs(uuid) TO authenticated',
];
const missing=required.filter((x)=>!sql.includes(x));
if(missing.length){console.error('Missing tariff facility contract failed:',missing);process.exitCode=1;}
else console.log('Missing tariff facility contract: all source invariants present');
