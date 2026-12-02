-- Forward-only privacy repair for the clinical change audit stream.
-- Preserve event identity and changed-field provenance without copying clinical row values.
BEGIN;

CREATE OR REPLACE FUNCTION public.audit_clinical_record_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  entity_id uuid;
  event_name text;
  changed text[] := ARRAY[]::text[];
BEGIN
  entity_id := CASE WHEN TG_OP = 'DELETE' THEN OLD.id ELSE NEW.id END;
  event_name := pg_catalog.lower(TG_TABLE_NAME || '_' || TG_OP);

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

  PERFORM public.record_system_audit(
    event_name,
    'clinical',
    TG_TABLE_NAME,
    entity_id,
    CASE WHEN TG_OP = 'DELETE' THEN 'warning' ELSE 'info' END,
    pg_catalog.jsonb_build_object(
      'operation', TG_OP,
      'table', TG_TABLE_NAME,
      'record_id', entity_id,
      'actor_id', auth.uid(),
      'changed_fields', pg_catalog.to_jsonb(changed)
    )
  );

  RETURN COALESCE(NEW, OLD);
END;
$function$;

-- Trigger execution is implicit; clients must not invoke this function directly.
REVOKE ALL ON FUNCTION public.audit_clinical_record_change() FROM PUBLIC, anon, authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
