-- Financial records are read through RLS-governed SELECT policies.
-- Mutations remain behind the existing authorized RPC/service workflows.
BEGIN;

REVOKE ALL PRIVILEGES ON TABLE
  public.invoices,
  public.invoice_items,
  public.payments,
  public.insurance_claims,
  public.billing_item_payments,
  public.billing_tariff_adjustments
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE
  public.invoices,
  public.invoice_items,
  public.payments,
  public.insurance_claims,
  public.billing_item_payments,
  public.billing_tariff_adjustments
TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
