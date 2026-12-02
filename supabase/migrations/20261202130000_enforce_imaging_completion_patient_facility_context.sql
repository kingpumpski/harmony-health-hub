-- Enforce the active patient-facility context before an imaging result
-- can complete or mutate linked service-order/queue lifecycle state.
-- Admin/IT-admin cross-facility behavior remains governed by the existing
-- assert_patient_facility_context helper, including its TEST-0001 isolation.
BEGIN;

CREATE OR REPLACE FUNCTION public.complete_imaging_order(
  _imaging_order_id uuid,
  _report text,
  _impression text
)
RETURNS public.imaging_orders
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  o public.imaging_orders;
  s public.service_orders;
  es text;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid, 'admin')
    OR public.has_role(uid, 'radiologist')
  ) THEN
    RAISE EXCEPTION 'Radiologist approval role required';
  END IF;

  IF NULLIF(btrim(COALESCE(_report, '')), '') IS NULL
     AND NULLIF(btrim(COALESCE(_impression, '')), '') IS NULL THEN
    RAISE EXCEPTION 'A report or impression is required before completion';
  END IF;

  SELECT * INTO o
  FROM public.imaging_orders
  WHERE id = _imaging_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Imaging order not found';
  END IF;

  -- Resolve and enforce patient facility context before any linked workflow
  -- mutation. The helper preserves the explicitly authorized admin behavior
  -- and prevents TEST-0001 users from crossing into another facility.
  PERFORM public.assert_patient_facility_context(o.patient_id);

  IF o.status <> 'in_progress' THEN
    RAISE EXCEPTION 'Imaging order must be in progress before completion';
  END IF;

  IF o.encounter_id IS NOT NULL THEN
    SELECT status INTO es
    FROM public.encounters
    WHERE id = o.encounter_id;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Linked encounter not found';
    END IF;

    IF es IN ('completed', 'cancelled') THEN
      RAISE EXCEPTION 'Cannot complete imaging for a completed or cancelled encounter';
    END IF;
  END IF;

  IF o.service_order_id IS NOT NULL THEN
    SELECT * INTO s
    FROM public.service_orders
    WHERE id = o.service_order_id
    FOR UPDATE;

    IF NOT FOUND
       OR s.patient_id <> o.patient_id
       OR s.related_entity_id <> o.id
       OR s.department <> 'imaging' THEN
      RAISE EXCEPTION 'Imaging service order linkage is invalid';
    END IF;

    IF s.status <> 'in_progress' THEN
      RAISE EXCEPTION 'Linked service order must be in progress before imaging completion';
    END IF;

    UPDATE public.service_orders
    SET status = 'completed',
        completed_at = now(),
        updated_at = now()
    WHERE id = s.id;

    UPDATE public.department_queues
    SET status = 'completed',
        completed_at = now(),
        updated_at = now()
    WHERE service_order_id = s.id;
  END IF;

  UPDATE public.imaging_orders
  SET report = NULLIF(btrim(COALESCE(_report, '')), ''),
      impression = NULLIF(btrim(COALESCE(_impression, '')), ''),
      status = 'completed',
      updated_at = now()
  WHERE id = o.id
  RETURNING * INTO o;

  IF o.requested_by IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM public.notifications
    WHERE recipient_user_id = o.requested_by
      AND related_entity_id = o.id
      AND category = 'other'
      AND title = 'Radiology report ready'
  ) THEN
    INSERT INTO public.notifications(
      recipient_user_id, title, message, severity, category, link,
      related_patient_id, related_entity_id, metadata
    ) VALUES (
      o.requested_by,
      'Radiology report ready',
      format(
        'The %s report for this patient is complete and ready for clinical review.',
        o.study_name
      ),
      CASE
        WHEN lower(COALESCE(o.priority, 'routine')) IN ('urgent', 'stat')
          THEN 'warning'
        ELSE 'info'
      END,
      'other',
      '/clinical-results',
      o.patient_id,
      o.id,
      jsonb_build_object(
        'workflow', 'imaging_result_review',
        'imaging_order_id', o.id,
        'encounter_id', o.encounter_id,
        'service_order_id', o.service_order_id,
        'priority', o.priority
      )
    );
  END IF;

  RETURN o;
END;
$function$;

REVOKE ALL ON FUNCTION public.complete_imaging_order(uuid, text, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complete_imaging_order(uuid, text, text)
  TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
