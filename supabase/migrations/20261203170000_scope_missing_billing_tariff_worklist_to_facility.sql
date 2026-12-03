-- Facility-scope the Accounts missing-tariff worklist.
-- Depends on the forward-only TEST-0001 shared facility-helper correction.
CREATE OR REPLACE FUNCTION public.get_missing_billing_tariffs(_patient_id uuid DEFAULT NULL)
RETURNS TABLE(
  invoice_item_id uuid, invoice_id uuid, patient_id uuid, description text,
  department text, service_code text, quantity integer, unit_price numeric,
  amount numeric, service_order_id uuid, service_order_status text,
  created_at timestamp with time zone
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'pg_catalog, public'
AS $function$
BEGIN
  IF NOT (
    public.has_role(auth.uid(),'admin')
    OR public.has_role(auth.uid(),'accountant')
    OR public.has_role(auth.uid(),'front_desk')
  ) THEN
    RAISE EXCEPTION 'Billing access denied';
  END IF;

  RETURN QUERY
  SELECT ii.id, ii.invoice_id, i.patient_id, ii.description, ii.department,
         COALESCE(ii.service_code, so.service_code),
         ii.quantity, ii.unit_price, ii.amount, so.id, so.status, ii.created_at
  FROM public.invoice_items ii
  JOIN public.invoices i ON i.id = ii.invoice_id
  JOIN public.patients p ON p.id = i.patient_id
  LEFT JOIN LATERAL (
    SELECT s.id, s.status, s.service_code
    FROM public.service_orders s
    WHERE s.invoice_item_id = ii.id AND s.status <> 'cancelled'
    ORDER BY s.created_at DESC
    LIMIT 1
  ) so ON true
  WHERE ii.amount <= 0
    AND ii.unit_price <= 0
    AND i.status IN ('pending','partially_paid')
    AND (_patient_id IS NULL OR i.patient_id = _patient_id)
    AND i.facility_id IS NOT NULL
    AND p.facility_id IS NOT DISTINCT FROM i.facility_id
    AND public.current_user_has_facility_access(i.facility_id)
  ORDER BY ii.created_at DESC;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_missing_billing_tariffs(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_missing_billing_tariffs(uuid) TO authenticated;
