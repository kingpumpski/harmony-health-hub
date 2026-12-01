-- Close a legacy authenticated bed-placement RPC path that predates the
-- stricter transfer_inpatient_bed workflow. Keep it available to trusted
-- SECURITY DEFINER wrappers, but require admission, patient and beds to share
-- one facility before any movement is recorded.

DO $migration$
DECLARE
  v_signature regprocedure := 'public.transfer_patient_ward_bed_workflow(uuid,uuid,uuid,uuid,text,text)'::regprocedure;
  v_definition text;
  v_admission_anchor text := 'IF v_admission.status <> ''admitted'' THEN RAISE EXCEPTION ''Admission is not active''; END IF;';
  v_destination_anchor text := 'v_destination_facility := v_destination.facility_id;';
  v_source_anchor text := 'IF v_source_facility IS DISTINCT FROM v_destination_facility THEN';
BEGIN
  v_definition := pg_catalog.pg_get_functiondef(v_signature);

  IF pg_catalog.strpos(v_definition, 'Admission facility does not match patient facility') = 0 THEN
    IF pg_catalog.strpos(v_definition, v_admission_anchor) = 0 THEN
      RAISE EXCEPTION 'Legacy bed movement admission anchor missing; refusing partial repair';
    END IF;
    v_definition := pg_catalog.replace(
      v_definition,
      v_admission_anchor,
      v_admission_anchor || E'\n  IF v_admission.facility_id IS NULL OR v_admission.facility_id IS DISTINCT FROM (SELECT p.facility_id FROM public.patients p WHERE p.id=_patient_id) THEN\n    RAISE EXCEPTION ''Admission facility does not match patient facility'';\n  END IF;'
    );
  END IF;

  IF pg_catalog.strpos(v_definition, 'Destination bed does not match admission facility') = 0 THEN
    IF pg_catalog.strpos(v_definition, v_destination_anchor) = 0 THEN
      RAISE EXCEPTION 'Legacy bed movement destination anchor missing; refusing partial repair';
    END IF;
    v_definition := pg_catalog.replace(
      v_definition,
      v_destination_anchor,
      v_destination_anchor || E'\n  IF v_destination_facility IS NULL OR v_destination_facility IS DISTINCT FROM v_admission.facility_id THEN\n    RAISE EXCEPTION ''Destination bed does not match admission facility'';\n  END IF;'
    );
  END IF;

  IF pg_catalog.strpos(v_definition, 'Source bed does not match admission facility') = 0 THEN
    IF pg_catalog.strpos(v_definition, v_source_anchor) = 0 THEN
      RAISE EXCEPTION 'Legacy bed movement source anchor missing; refusing partial repair';
    END IF;
    v_definition := pg_catalog.replace(
      v_definition,
      v_source_anchor,
      E'IF v_source_facility IS DISTINCT FROM v_destination_facility OR v_source_facility IS DISTINCT FROM v_admission.facility_id THEN\n      RAISE EXCEPTION ''Source bed does not match admission facility'';'
    );
  END IF;

  IF pg_catalog.strpos(v_definition, 'Admission facility does not match patient facility') = 0
     OR pg_catalog.strpos(v_definition, 'Destination bed does not match admission facility') = 0
     OR pg_catalog.strpos(v_definition, 'Source bed does not match admission facility') = 0 THEN
    RAISE EXCEPTION 'Legacy bed movement facility guards were not fully installed';
  END IF;

  EXECUTE v_definition;
  EXECUTE format('ALTER FUNCTION %s SET search_path TO %L', v_signature, '');
  EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', v_signature);
  EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_signature);
  PERFORM pg_catalog.pg_notify('pgrst', 'reload schema');
END;
$migration$;
