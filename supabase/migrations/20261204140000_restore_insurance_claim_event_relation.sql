-- Restore the append-only insurance claim event relation required by live claim workflows.
-- The historical creator migration is blocked by duplicate-version/schema provenance conflicts.
-- This is a forward-only, narrowly scoped repair candidate; it is not deployed.
BEGIN;

CREATE TABLE public.insurance_claim_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  claim_id uuid NOT NULL REFERENCES public.insurance_claims(id) ON DELETE CASCADE,
  event_type text NOT NULL,
  from_status text,
  to_status text,
  notes text,
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_claim_events_claim
  ON public.insurance_claim_events(claim_id, created_at DESC);

ALTER TABLE public.insurance_claim_events ENABLE ROW LEVEL SECURITY;

CREATE POLICY insurance_claim_events_facility_read
  ON public.insurance_claim_events
  FOR SELECT
  TO authenticated
  USING (
    auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.insurance_claims c
      WHERE c.id = insurance_claim_events.claim_id
        AND (
          public.has_role(auth.uid(),'admin')
          OR public.has_role(auth.uid(),'accountant')
          OR public.has_role(auth.uid(),'practitioner')
        )
        AND public.has_facility_access(auth.uid(),c.facility_id)
    )
  );

REVOKE ALL ON TABLE public.insurance_claim_events FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.insurance_claim_events TO authenticated;
GRANT ALL ON TABLE public.insurance_claim_events TO service_role;

COMMENT ON TABLE public.insurance_claim_events IS
  'Append-only insurance claim lifecycle events; client writes are restricted to SECURITY DEFINER workflow RPCs.';

COMMIT;
