-- Restore the RPC-only service-order lifecycle boundary.
-- The canonical payment-gating migration removed direct UPDATE access; the
-- legacy HIMS compatibility migration later reintroduced an authenticated
-- UPDATE policy. Lifecycle changes remain owned by the reviewed SECURITY DEFINER RPCs.
BEGIN;

DROP POLICY IF EXISTS service_orders_release ON public.service_orders;

-- Remove the legacy table-level grant as defense in depth. RLS without an
-- UPDATE policy already filters writes, but the RPC-only contract should not
-- leave authenticated with UPDATE privilege on the base table.
REVOKE UPDATE ON TABLE public.service_orders FROM PUBLIC, anon, authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
