-- Narrow pharmacy table ACL correction.
-- Preserve authenticated read access and the existing SECURITY DEFINER lifecycle RPCs.
-- Goods receipt writes remain directly available to authenticated pharmacist/admin
-- sessions because matching RLS policies explicitly govern that workflow.
BEGIN;

REVOKE ALL PRIVILEGES ON TABLE
  public.pharmacy_dispensing_plans,
  public.pharmacy_pos_sales,
  public.pharmacy_goods_receipts
FROM PUBLIC, anon;

REVOKE ALL PRIVILEGES ON TABLE
  public.pharmacy_dispensing_plans,
  public.pharmacy_pos_sales
FROM authenticated;

GRANT SELECT ON TABLE
  public.pharmacy_dispensing_plans,
  public.pharmacy_pos_sales
TO authenticated;

COMMIT;
