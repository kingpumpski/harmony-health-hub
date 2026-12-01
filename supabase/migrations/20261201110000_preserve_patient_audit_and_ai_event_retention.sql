-- Forward-only correction: preserve patient deletion audit events and AI actor provenance.
-- This migration repairs the nullable-FK contract without rewriting historical rows.

BEGIN;

-- Both audit stores intentionally retain events after patient deletion. A newly
-- inserted AFTER DELETE event must therefore have no live patient FK value.
ALTER TABLE public.patient_audit
  ALTER COLUMN patient_id DROP NOT NULL;
ALTER TABLE public.patient_audit
  DROP CONSTRAINT IF EXISTS patient_audit_patient_id_fkey;
ALTER TABLE public.patient_audit
  ADD CONSTRAINT patient_audit_patient_id_fkey
  FOREIGN KEY (patient_id) REFERENCES public.patients(id) ON DELETE SET NULL;

ALTER TABLE public.patient_audit_log
  ALTER COLUMN patient_id DROP NOT NULL;
ALTER TABLE public.patient_audit_log
  DROP CONSTRAINT IF EXISTS patient_audit_log_patient_id_fkey;
ALTER TABLE public.patient_audit_log
  ADD CONSTRAINT patient_audit_log_patient_id_fkey
  FOREIGN KEY (patient_id) REFERENCES public.patients(id) ON DELETE SET NULL;

CREATE OR REPLACE FUNCTION public.audit_patient_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  changed text[] := ARRAY[]::text[];
BEGIN
  IF TG_OP = 'UPDATE' THEN
    SELECT COALESCE(pg_catalog.array_agg(diff.key ORDER BY diff.key), ARRAY[]::text[])
    INTO changed
    FROM (
      SELECT COALESCE(o.key, n.key) AS key
      FROM pg_catalog.jsonb_each(pg_catalog.to_jsonb(OLD)) o
      FULL JOIN pg_catalog.jsonb_each(pg_catalog.to_jsonb(NEW)) n ON n.key = o.key
      WHERE o.value IS DISTINCT FROM n.value
    ) diff;
  ELSIF TG_OP = 'INSERT' THEN
    changed := ARRAY['record_created'];
  ELSE
    changed := ARRAY['record_deleted'];
  END IF;

  INSERT INTO public.patient_audit_log(
    patient_id, changed_by, action, old_record, new_record, changed_fields
  )
  VALUES (
    CASE WHEN TG_OP = 'DELETE' THEN NULL::uuid ELSE NEW.id END,
    auth.uid(),
    TG_OP,
    NULL,
    NULL,
    changed
  );

  RETURN COALESCE(NEW, OLD);
END;
$function$;

CREATE OR REPLACE FUNCTION public.audit_patient_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  changed text[] := ARRAY[]::text[];
BEGIN
  IF TG_OP = 'UPDATE' THEN
    SELECT COALESCE(pg_catalog.array_agg(diff.key ORDER BY diff.key), ARRAY[]::text[])
    INTO changed
    FROM (
      SELECT COALESCE(o.key, n.key) AS key
      FROM pg_catalog.jsonb_each(pg_catalog.to_jsonb(OLD)) o
      FULL JOIN pg_catalog.jsonb_each(pg_catalog.to_jsonb(NEW)) n ON n.key = o.key
      WHERE o.value IS DISTINCT FROM n.value
    ) diff;
  ELSIF TG_OP = 'INSERT' THEN
    changed := ARRAY['record_created'];
  ELSE
    changed := ARRAY['record_deleted'];
  END IF;

  INSERT INTO public.patient_audit(
    patient_id, actor_user_id, operation, changed_fields, old_record, new_record
  )
  VALUES (
    CASE WHEN TG_OP = 'DELETE' THEN NULL::uuid ELSE NEW.id END,
    auth.uid(),
    TG_OP,
    pg_catalog.to_jsonb(changed),
    NULL,
    NULL
  );

  RETURN COALESCE(NEW, OLD);
END;
$function$;

REVOKE ALL ON FUNCTION public.audit_patient_changes() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.audit_patient_change() FROM PUBLIC, anon, authenticated;

-- ON DELETE SET NULL must be paired with a nullable actor column; event rows
-- remain append-only and retain their timestamp/type/metadata after account deletion.
ALTER TABLE public.ai_clinical_events
  ALTER COLUMN actor_id DROP NOT NULL;

NOTIFY pgrst, 'reload schema';
COMMIT;
