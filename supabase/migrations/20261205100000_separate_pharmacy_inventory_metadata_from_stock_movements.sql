-- Keep inventory metadata maintenance separate from stock accounting until the
-- append-only stock-movement and Goods Receipt workflow is deployed.
--
-- This forward-only bridge deliberately preserves existing RPC signatures and
-- role/facility checks. It does not rewrite existing balances or block dispense/POS.

CREATE OR REPLACE FUNCTION public.create_pharmacy_inventory_item(
  _drug_name text,
  _brand_name text,
  _generic_name text,
  _strength text,
  _form text,
  _supplier text,
  _batch_number text,
  _expiry_date date,
  _stock_quantity integer,
  _reorder_level integer,
  _unit_price numeric,
  _category text DEFAULT 'Uncategorized'::text
)
RETURNS public.pharmacy_inventory
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  result public.pharmacy_inventory;
  v_uid uuid := auth.uid();
  v_facility uuid := public.current_user_facility_id();
  v_catalogue_id uuid;
BEGIN
  IF v_uid IS NULL OR NOT (
    public.has_role(v_uid, 'admin')
    OR public.has_role(v_uid, 'it_admin')
    OR public.has_role(v_uid, 'system_superuser')
    OR public.has_role(v_uid, 'pharmacist')
    OR public.current_user_has_catalogue_create_permission('create_items')
  ) THEN
    RAISE EXCEPTION 'Pharmacy inventory management permission required';
  END IF;

  IF v_facility IS NULL THEN
    RAISE EXCEPTION 'Select an active facility before adding medication to the store';
  END IF;
  IF pg_catalog.length(pg_catalog.btrim(COALESCE(_drug_name, ''))) < 2 THEN
    RAISE EXCEPTION 'Drug name must contain at least two characters';
  END IF;
  IF COALESCE(_stock_quantity, 0) <> 0 THEN
    RAISE EXCEPTION 'Initial stock cannot be entered through catalogue setup. Use the controlled Goods Receipt workflow when available.';
  END IF;
  IF COALESCE(_reorder_level, 0) < 0 OR COALESCE(_unit_price, 0) < 0 THEN
    RAISE EXCEPTION 'Inventory values cannot be negative';
  END IF;
  IF _expiry_date IS NOT NULL AND _expiry_date < CURRENT_DATE THEN
    RAISE EXCEPTION 'Expiry date cannot be in the past';
  END IF;

  INSERT INTO public.medication_catalogue(name, category, generic_name, strength, form, created_by)
  VALUES (
    pg_catalog.btrim(_drug_name),
    COALESCE(NULLIF(pg_catalog.btrim(_category), ''), 'Uncategorized'),
    NULLIF(pg_catalog.btrim(_generic_name), ''),
    NULLIF(pg_catalog.btrim(_strength), ''),
    NULLIF(pg_catalog.btrim(_form), ''),
    v_uid
  )
  ON CONFLICT DO NOTHING;

  SELECT c.id INTO v_catalogue_id
  FROM public.medication_catalogue c
  WHERE pg_catalog.lower(pg_catalog.btrim(c.name)) = pg_catalog.lower(pg_catalog.btrim(_drug_name))
    AND pg_catalog.lower(pg_catalog.btrim(COALESCE(c.generic_name, ''))) = pg_catalog.lower(pg_catalog.btrim(COALESCE(_generic_name, '')))
    AND pg_catalog.lower(pg_catalog.btrim(COALESCE(c.strength, ''))) = pg_catalog.lower(pg_catalog.btrim(COALESCE(_strength, '')))
    AND pg_catalog.lower(pg_catalog.btrim(COALESCE(c.form, ''))) = pg_catalog.lower(pg_catalog.btrim(COALESCE(_form, '')))
  LIMIT 1;

  IF v_catalogue_id IS NULL THEN
    RAISE EXCEPTION 'Could not resolve global medication catalogue entry';
  END IF;

  INSERT INTO public.pharmacy_inventory(
    catalogue_id, facility_id, drug_name, brand_name, generic_name, strength, form,
    supplier, batch_number, expiry_date, stock_quantity, reorder_level, unit_price,
    nhis_patient_price, nhis_claim_amount, active
  )
  VALUES (
    v_catalogue_id, v_facility, pg_catalog.btrim(_drug_name),
    NULLIF(pg_catalog.btrim(_brand_name), ''),
    NULLIF(pg_catalog.btrim(_generic_name), ''),
    NULLIF(pg_catalog.btrim(_strength), ''),
    NULLIF(pg_catalog.btrim(_form), ''),
    NULLIF(pg_catalog.btrim(_supplier), ''),
    NULLIF(pg_catalog.btrim(_batch_number), ''),
    _expiry_date, 0, COALESCE(_reorder_level, 0), COALESCE(_unit_price, 0),
    0, 0, true
  )
  RETURNING * INTO result;

  PERFORM public.record_system_audit(
    'pharmacy_inventory_created', 'pharmacy', 'pharmacy_inventory', result.id, 'info',
    pg_catalog.jsonb_build_object(
      'drug_name', result.drug_name,
      'stock_quantity', result.stock_quantity,
      'facility_id', v_facility,
      'catalogue_id', v_catalogue_id,
      'actor_id', v_uid
    )
  );
  RETURN result;
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'This medication is already in the facility store. Select it and edit the existing stock item.';
END;
$function$;

CREATE OR REPLACE FUNCTION public.update_pharmacy_inventory_item(
  _item_id uuid,
  _drug_name text,
  _brand_name text,
  _generic_name text,
  _strength text,
  _form text,
  _supplier text,
  _batch_number text,
  _expiry_date date,
  _stock_quantity integer,
  _reorder_level integer,
  _unit_price numeric,
  _barcode text DEFAULT NULL::text,
  _nhis_patient_price numeric DEFAULT 0,
  _nhis_claim_amount numeric DEFAULT 0,
  _category text DEFAULT NULL::text
)
RETURNS public.pharmacy_inventory
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  r public.pharmacy_inventory;
  v_uid uuid := auth.uid();
  v_facility uuid := public.current_user_facility_id();
BEGIN
  IF v_uid IS NULL OR NOT (
    public.has_role(v_uid, 'admin')
    OR public.has_role(v_uid, 'it_admin')
    OR public.has_role(v_uid, 'system_superuser')
    OR public.has_role(v_uid, 'pharmacist')
    OR public.current_user_has_catalogue_create_permission('create_items')
  ) THEN
    RAISE EXCEPTION 'Pharmacy inventory management permission required';
  END IF;
  IF v_facility IS NULL THEN
    RAISE EXCEPTION 'Select an active facility before updating inventory';
  END IF;
  IF _item_id IS NULL THEN
    RAISE EXCEPTION 'Inventory item is required';
  END IF;
  IF pg_catalog.length(pg_catalog.btrim(COALESCE(_drug_name, ''))) < 2 THEN
    RAISE EXCEPTION 'Drug name must contain at least two characters';
  END IF;
  IF COALESCE(_reorder_level, 0) < 0
    OR COALESCE(_unit_price, 0) < 0
    OR COALESCE(_nhis_patient_price, 0) < 0
    OR COALESCE(_nhis_claim_amount, 0) < 0 THEN
    RAISE EXCEPTION 'Inventory values cannot be negative';
  END IF;
  IF _expiry_date IS NOT NULL AND _expiry_date < CURRENT_DATE THEN
    RAISE EXCEPTION 'Expiry date cannot be in the past';
  END IF;

  SELECT * INTO r
  FROM public.pharmacy_inventory
  WHERE id = _item_id AND facility_id = v_facility AND active
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active pharmacy inventory item was not found in the active facility';
  END IF;
  IF _stock_quantity IS DISTINCT FROM r.stock_quantity THEN
    RAISE EXCEPTION 'Stock quantity cannot be changed through inventory details. Use a controlled stock movement workflow.';
  END IF;

  UPDATE public.pharmacy_inventory
  SET drug_name = pg_catalog.btrim(_drug_name),
      brand_name = NULLIF(pg_catalog.btrim(_brand_name), ''),
      generic_name = NULLIF(pg_catalog.btrim(_generic_name), ''),
      strength = NULLIF(pg_catalog.btrim(_strength), ''),
      form = NULLIF(pg_catalog.btrim(_form), ''),
      supplier = NULLIF(pg_catalog.btrim(_supplier), ''),
      batch_number = NULLIF(pg_catalog.btrim(_batch_number), ''),
      expiry_date = _expiry_date,
      reorder_level = COALESCE(_reorder_level, 0),
      unit_price = COALESCE(_unit_price, 0),
      barcode = NULLIF(pg_catalog.btrim(_barcode), ''),
      nhis_patient_price = COALESCE(_nhis_patient_price, 0),
      nhis_claim_amount = COALESCE(_nhis_claim_amount, 0),
      updated_at = pg_catalog.now()
  WHERE id = _item_id AND facility_id = v_facility AND active
  RETURNING * INTO r;

  IF r.catalogue_id IS NOT NULL AND NULLIF(pg_catalog.btrim(_category), '') IS NOT NULL THEN
    UPDATE public.medication_catalogue
    SET category = pg_catalog.btrim(_category), updated_at = pg_catalog.now()
    WHERE id = r.catalogue_id;
  END IF;

  PERFORM public.record_system_audit(
    'pharmacy_inventory_updated', 'pharmacy', 'pharmacy_inventory', r.id, 'info',
    pg_catalog.jsonb_build_object(
      'drug_name', r.drug_name,
      'stock_quantity', r.stock_quantity,
      'unit_price', r.unit_price,
      'facility_id', v_facility,
      'actor_id', v_uid
    )
  );
  RETURN r;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_pharmacy_inventory_item(text,text,text,text,text,text,text,date,integer,integer,numeric,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_pharmacy_inventory_item(text,text,text,text,text,text,text,date,integer,integer,numeric,text) TO authenticated;

REVOKE ALL ON FUNCTION public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_pharmacy_inventory_item(uuid,text,text,text,text,text,text,text,date,integer,integer,numeric,text,numeric,numeric,text) TO authenticated;


-- The Pharmacy UI reads inventory through get_pharmacy_workspace(). Direct
-- table access is not required by the reviewed client workflow. Preserve the
-- authenticated read path while removing non-row-level privileges (including
-- TRUNCATE, TRIGGER and MAINTAIN) from client roles.
REVOKE ALL PRIVILEGES ON TABLE public.pharmacy_inventory FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.pharmacy_inventory TO authenticated;
