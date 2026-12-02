-- Laboratory orders and results are exposed to authenticated readers through
-- existing clinical/facility RLS policies. Mutations remain in authorized
-- workflow RPCs and service-role integrations.
BEGIN;

REVOKE ALL PRIVILEGES ON TABLE public.lab_orders, public.lab_results
  FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE public.lab_orders, public.lab_results
  TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
