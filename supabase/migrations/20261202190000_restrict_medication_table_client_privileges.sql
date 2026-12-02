-- Medication records and stock are read through existing authenticated RLS
-- policies. Mutations continue through the established medication and inventory
-- workflow RPCs / service-role integrations.
BEGIN;

REVOKE ALL PRIVILEGES ON TABLE
  public.medication_administrations,
  public.prescriptions,
  public.pharmacy_inventory
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE
  public.medication_administrations,
  public.prescriptions,
  public.pharmacy_inventory
TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
