BEGIN;

SELECT plan(8);

SELECT ok(
  (SELECT prosecdef FROM pg_proc WHERE oid = 'public.get_canteen_active_patient_orders()'::regprocedure),
  'canteen patient-order reader remains SECURITY DEFINER'
);
SELECT ok(
  (SELECT proconfig @> ARRAY['search_path=""']::text[] FROM pg_proc WHERE oid = 'public.get_canteen_active_patient_orders()'::regprocedure),
  'canteen patient-order reader has an empty search path'
);
SELECT ok(
  has_function_privilege('authenticated', 'public.get_canteen_active_patient_orders()', 'EXECUTE'),
  'authenticated canteen workflow retains the RPC entry point'
);
SELECT ok(
  NOT has_function_privilege('anon', 'public.get_canteen_active_patient_orders()', 'EXECUTE'),
  'anonymous users cannot execute the canteen patient-order reader'
);
SELECT ok(
  pg_get_function_result('public.get_canteen_active_patient_orders()'::regprocedure)
    = 'TABLE(order_id uuid, patient_id uuid, patient_code text, patient_name text, meal_type text, scheduled_for timestamp with time zone, order_status text, plan_type text, dietary_restrictions text)',
  'RPC result contains only patient identity and meal-service fields'
);
SELECT ok(
  position('chronic_conditions' in pg_get_functiondef('public.get_canteen_active_patient_orders()'::regprocedure)) = 0
  AND position('public.diagnoses' in pg_get_functiondef('public.get_canteen_active_patient_orders()'::regprocedure)) = 0
  AND position('meal_notes' in pg_get_functiondef('public.get_canteen_active_patient_orders()'::regprocedure)) = 0,
  'RPC definition does not read diagnoses, chronic conditions or free-text meal notes'
);
SELECT ok(
  position('mo.facility_id = v_facility' in pg_get_functiondef('public.get_canteen_active_patient_orders()'::regprocedure)) > 0
  AND position('p.facility_id = mo.facility_id' in pg_get_functiondef('public.get_canteen_active_patient_orders()'::regprocedure)) > 0,
  'RPC enforces active facility and patient-order facility lineage'
);
SELECT ok(
  position('mp.facility_id = mo.facility_id' in pg_get_functiondef('public.get_canteen_active_patient_orders()'::regprocedure)) > 0
  AND position('mp.patient_id = p.id' in pg_get_functiondef('public.get_canteen_active_patient_orders()'::regprocedure)) > 0,
  'linked dietary plan must belong to the same patient and facility'
);

SELECT * FROM finish();
ROLLBACK;
