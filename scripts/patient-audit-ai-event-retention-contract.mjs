import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const migration = readFileSync(new URL('../supabase/migrations/20261201110000_preserve_patient_audit_and_ai_event_retention.sql', import.meta.url), 'utf8');
const databaseContract = readFileSync(new URL('../supabase/tests/database/patient_audit_ai_event_retention_contract.sql', import.meta.url), 'utf8');

for (const table of ['patient_audit', 'patient_audit_log']) {
  assert.ok(
    migration.includes(`ALTER TABLE public.${table}\n  ALTER COLUMN patient_id DROP NOT NULL;`),
    table + ' patient_id must be nullable'
  );
  assert.ok(
    migration.includes(`FOREIGN KEY (patient_id) REFERENCES public.patients(id) ON DELETE SET NULL;`),
    table + ' patient FK must preserve deletion events'
  );
}

for (const fn of ['audit_patient_change', 'audit_patient_changes']) {
  const start = migration.indexOf('CREATE OR REPLACE FUNCTION public.' + fn + '()');
  assert.notEqual(start, -1, 'missing replacement function ' + fn);
  const end = migration.indexOf('$function$;', start);
  assert.notEqual(end, -1, 'unterminated replacement function ' + fn);
  const body = migration.slice(start, end);
  assert.ok(
    body.includes("CASE WHEN TG_OP = 'DELETE' THEN NULL::uuid ELSE NEW.id END"),
    fn + ' must not insert a dangling patient FK on DELETE'
  );
  assert.ok(body.includes('old_record, new_record'), fn + ' must preserve audit column contract');
  assert.ok(body.includes('    NULL,\n    NULL,'), fn + ' must not persist full patient row snapshots');
}

assert.ok(
  migration.includes('ALTER TABLE public.ai_clinical_events\n  ALTER COLUMN actor_id DROP NOT NULL;'),
  'AI event actor_id must be nullable for ON DELETE SET NULL'
);
assert.ok(databaseContract.includes('SELECT plan(7);'));
assert.ok(databaseContract.includes("'public.audit_patient_change()'::regprocedure") === false, 'database test uses valid function signatures');
assert.ok(databaseContract.includes("public.audit_patient_change()'::regprocedure"));
assert.ok(databaseContract.includes("public.audit_patient_changes()'::regprocedure"));
assert.ok(databaseContract.includes('ai_clinical_events_actor_id_fkey'));
assert.ok(migration.includes('REVOKE ALL ON FUNCTION public.audit_patient_changes() FROM PUBLIC, anon, authenticated;'));
assert.ok(migration.includes('REVOKE ALL ON FUNCTION public.audit_patient_change() FROM PUBLIC, anon, authenticated;'));

console.log('[patient-audit-ai-event-retention] forward migration and database contract passed');
