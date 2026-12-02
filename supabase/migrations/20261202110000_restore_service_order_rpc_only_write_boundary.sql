-- Restore the RPC-only service-order lifecycle boundary.
-- The canonical payment-gating migration removed direct UPDATE access; the
-- legacy HIMS compatibility migration later reintroduced an authenticated
-- UPDATE policy. Lifecycle changes remain owned by the reviewed SECURITY DEFINER RPCs.
BEGIN;

DROP POLICY IF EXISTS service_orders_release ON public.service_orders;

NOTIFY pgrst, 'reload schema';
COMMIT;
