BEGIN;

SELECT plan(3);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'complete_imaging_order'
      AND pg_get_function_identity_arguments(p.oid) =
        '_imaging_order_id uuid, _report text, _impression text'
  ),
  'imaging completion RPC retains its public signature'
);

SELECT ok(
  position(
    'public.assert_patient_facility_context(o.patient_id)'
    IN pg_get_functiondef(
      'public.complete_imaging_order(uuid,text,text)'::regprocedure
    )
  ) > 0
  AND position(
    'public.assert_patient_facility_context(o.patient_id)'
    IN pg_get_functiondef(
      'public.complete_imaging_order(uuid,text,text)'::regprocedure
    )
  ) < position(
    'update public.service_orders'
    IN lower(pg_get_functiondef(
      'public.complete_imaging_order(uuid,text,text)'::regprocedure
    ))
  )
  AND position(
    'public.assert_patient_facility_context(o.patient_id)'
    IN pg_get_functiondef(
      'public.complete_imaging_order(uuid,text,text)'::regprocedure
    )
  ) < position(
    'update public.imaging_orders'
    IN lower(pg_get_functiondef(
      'public.complete_imaging_order(uuid,text,text)'::regprocedure
    ))
  ),
  'patient facility context is asserted before imaging and linked workflow writes'
);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_proc p
    WHERE p.oid =
      'public.complete_imaging_order(uuid,text,text)'::regprocedure
      AND p.prosecdef
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @>
        ARRAY['search_path=""']::text[]
      AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
      AND has_function_privilege('service_role', p.oid, 'EXECUTE')
      AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
  ),
  'imaging completion remains SECURITY DEFINER, search-path pinned, authenticated/service-role only'
);

SELECT * FROM finish();
ROLLBACK;
