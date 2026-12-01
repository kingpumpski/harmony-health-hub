BEGIN;
SELECT plan(7);

SELECT ok(
  (SELECT is_nullable = 'YES'
   FROM information_schema.columns
   WHERE table_schema='public' AND table_name='patient_audit' AND column_name='patient_id'),
  'patient_audit.patient_id is nullable'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_constraint
          WHERE conrelid='public.patient_audit'::regclass
            AND conname='patient_audit_patient_id_fkey'
            AND contype='f' AND confdeltype='n'),
  'patient_audit patient FK uses ON DELETE SET NULL'
);

SELECT ok(
  (SELECT is_nullable = 'YES'
   FROM information_schema.columns
   WHERE table_schema='public' AND table_name='patient_audit_log' AND column_name='patient_id'),
  'patient_audit_log.patient_id is nullable'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_constraint
          WHERE conrelid='public.patient_audit_log'::regclass
            AND conname='patient_audit_log_patient_id_fkey'
            AND contype='f' AND confdeltype='n'),
  'patient_audit_log patient FK uses ON DELETE SET NULL'
);

SELECT ok(
  (SELECT pg_get_functiondef('public.audit_patient_change()'::regprocedure)
          LIKE '%THEN NULL::uuid ELSE NEW.id END%')
  AND
  (SELECT pg_get_functiondef('public.audit_patient_changes()'::regprocedure)
          LIKE '%THEN NULL::uuid ELSE NEW.id END%'),
  'both patient audit triggers detach the patient FK on DELETE'
);

SELECT ok(
  (SELECT is_nullable = 'YES'
   FROM information_schema.columns
   WHERE table_schema='public' AND table_name='ai_clinical_events' AND column_name='actor_id'),
  'ai_clinical_events.actor_id is nullable'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_constraint
          WHERE conrelid='public.ai_clinical_events'::regclass
            AND conname='ai_clinical_events_actor_id_fkey'
            AND contype='f' AND confdeltype='n'),
  'AI event actor FK retains ON DELETE SET NULL semantics'
);

SELECT * FROM finish();
ROLLBACK;
