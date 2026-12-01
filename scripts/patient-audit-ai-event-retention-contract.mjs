import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const migration = readFileSync(new URL('../supabase/migrations/20261201110000_preserve_patient_audit_and_ai_event_retention.sql', import.meta.url), 'utf8');
const databaseContract = readFileSync(new URL('../supabase/tests/database/patient_audit_ai_event_retention_contract.sql', import.meta.url), 'utf8');

for (const table of ['patient_audit', 'patient_audit_log']) {
  assert.match(migration, new RegExp('ALTER TABLE public\\.' + table + '[\\s\\S]*ALTER COLUMN patient_id DROP NOT NULL', 'i'));
  assert.match(migration, new RegExp(table + '[\\s\\S]*ON DELETE SET NULL', 'i'));
}
for (const fn of ['audit_patient_change', 'audit_patient_changes']) {
  const start = migration.indexOf('CREATE OR REPLACE FUNCTION public.' + fn + '()');
  assert.notEqual(start, -1, 'missing replacement function ' + fn);
  const end = migration.indexOf('$function$;', start);
  assert.notEqual(end, -1, 'unterminated replacement function ' + fn);
  const body = migration.slice(start, end);
  assert.match(body, /CASE WHEN TG_OP = 'DELETE' THEN NULL::uuid ELSE NEW\.id END/i, fn + ' must not insert a dangling patient FK on DELETE');
  assert.match(body, /old_record, new_record/i);
  assert.match(body, /NULL,[\\s\\S]*NULL/i, fn + ' must not persist full patient row snapshots');
}
assert.match(migration, /ALTER TABLE public\\.ai_clinical_events[\\s\\S]*ALTER COLUMN actor_id DROP NOT NULL/i);
assert.match(databaseContract, /SELECT plan\\(7\\)/);
assert.match(databaseContract, /audit_patient_change\\(\)/);
assert.match(databaseContract, /audit_patient_changes\\(\)/);
assert.match(databaseContract, /ai_clinical_events_actor_id_fkey/);
assert.match(migration, /REVOKE ALL ON FUNCTION public\\.audit_patient_changes\\(\\) FROM PUBLIC, anon, authenticated/i);
assert.match(migration, /REVOKE ALL ON FUNCTION public\\.audit_patient_change\\(\\) FROM PUBLIC, anon, authenticated/i);

console.log('[patient-audit-ai-event-retention] forward migration and database contract passed');
