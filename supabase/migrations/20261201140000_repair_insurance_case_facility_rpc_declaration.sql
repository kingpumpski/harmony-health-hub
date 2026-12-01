-- Repair the insurance-case facility RPC after the earlier dynamic rewrite
-- failed to match the multiline DECLARE block in the source function.
-- This migration is forward-only and fails closed if the expected definition drifts.

DO $migration$
DECLARE
  v_signature regprocedure := 'public.update_insurance_case(uuid,text,text,text,numeric,numeric,text)'::regprocedure;
  v_definition text;
  v_update_anchor text := 'UPDATE public.insurance_cases SET';
  v_guard_anchor text := 'SELECT ic.patient_id,ic.facility_id INTO v_patient_id,v_case_facility';
BEGIN
  v_definition := pg_catalog.pg_get_functiondef(v_signature);

  IF pg_catalog.strpos(v_definition, 'v_patient_id uuid') = 0
     OR pg_catalog.strpos(v_definition, 'v_case_facility uuid') = 0
     OR pg_catalog.strpos(v_definition, 'v_patient_facility uuid') = 0 THEN
    v_definition := pg_catalog.regexp_replace(
      v_definition,
      'DECLARE[[:space:]]+v public[.]insurance_cases;',
      'DECLARE v public.insurance_cases; v_patient_id uuid; v_case_facility uuid; v_patient_facility uuid;',
      'i'
    );
  END IF;

  IF pg_catalog.strpos(v_definition, 'v_patient_id uuid') = 0
     OR pg_catalog.strpos(v_definition, 'v_case_facility uuid') = 0
     OR pg_catalog.strpos(v_definition, 'v_patient_facility uuid') = 0 THEN
    RAISE EXCEPTION 'Insurance-case facility RPC declaration anchor missing; refusing partial repair';
  END IF;

  IF pg_catalog.strpos(v_definition, v_guard_anchor) = 0 THEN
    IF pg_catalog.strpos(v_definition, v_update_anchor) = 0 THEN
      RAISE EXCEPTION 'Insurance-case UPDATE anchor missing; refusing partial repair';
    END IF;

    v_definition := pg_catalog.replace(
      v_definition,
      v_update_anchor,
      E'SELECT ic.patient_id,ic.facility_id INTO v_patient_id,v_case_facility FROM public.insurance_cases ic WHERE ic.id=_id FOR UPDATE;\n'
      || E'  IF NOT FOUND THEN RAISE EXCEPTION ''Insurance case not found''; END IF;\n'
      || E'  PERFORM public.assert_patient_facility_context(v_patient_id);\n'
      || E'  SELECT p.facility_id INTO v_patient_facility FROM public.patients p WHERE p.id=v_patient_id;\n'
      || E'  IF v_patient_facility IS NULL OR v_case_facility IS DISTINCT FROM v_patient_facility THEN\n'
      || E'    RAISE EXCEPTION ''Insurance case facility does not match patient facility'';\n'
      || E'  END IF;\n  '
      || v_update_anchor
    );
  END IF;

  IF pg_catalog.strpos(v_definition, v_guard_anchor) = 0 THEN
    RAISE EXCEPTION 'Insurance-case facility guard was not installed; refusing partial repair';
  END IF;

  EXECUTE v_definition;
  EXECUTE format('ALTER FUNCTION %s SET search_path TO %L', v_signature, 'pg_catalog, public');
  EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', v_signature);
  EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_signature);
  PERFORM pg_catalog.pg_notify('pgrst', 'reload schema');
END;
$migration$;
