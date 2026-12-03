-- Restrict insurance data tables to their intended authenticated/RLS access paths.
-- This is a forward-only candidate; do not apply until migration identity and
-- disposable PostgreSQL 17 replay gates have passed.

REVOKE ALL PRIVILEGES ON TABLE
  public.insurance_cases,
  public.insurance_claims,
  public.insurance_companies,
  public.insurance_service_tariffs
FROM PUBLIC, anon, authenticated;

-- Case and claim rows are read through facility-scoped RLS and written through
-- authenticated SECURITY DEFINER lifecycle RPCs.
GRANT SELECT ON TABLE
  public.insurance_cases,
  public.insurance_claims
TO authenticated;

-- Master insurer and tariff configuration retains its existing authenticated
-- administrator/accountant RLS policies and direct CRUD application contract.
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE
  public.insurance_companies,
  public.insurance_service_tariffs
TO authenticated;
