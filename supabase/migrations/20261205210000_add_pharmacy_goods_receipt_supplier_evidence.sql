-- Private, receipt-bound supplier evidence. This migration depends on the
-- facility-scoped Goods Receipt workflow and does not reuse patient buckets.
BEGIN;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'pharmacy-supplier-evidence',
  'pharmacy-supplier-evidence',
  false,
  10485760,
  ARRAY['application/pdf','image/jpeg','image/png']::text[]
)
ON CONFLICT (id) DO NOTHING;

DO $guard$
DECLARE configured storage.buckets;
BEGIN
  SELECT * INTO configured FROM storage.buckets
  WHERE id = 'pharmacy-supplier-evidence';
  IF NOT FOUND OR configured.public IS DISTINCT FROM false
    OR configured.file_size_limit IS DISTINCT FROM 10485760
    OR configured.allowed_mime_types IS DISTINCT FROM ARRAY['application/pdf','image/jpeg','image/png']::text[] THEN
    RAISE EXCEPTION 'pharmacy-supplier-evidence bucket exists with unexpected security configuration';
  END IF;
END;
$guard$;

CREATE TABLE public.pharmacy_goods_receipt_evidence (
  id uuid PRIMARY KEY,
  facility_id uuid NOT NULL REFERENCES public.healthcare_facilities(id) ON DELETE RESTRICT,
  receipt_id uuid NOT NULL REFERENCES public.pharmacy_goods_receipts(id) ON DELETE RESTRICT,
  version integer NOT NULL CHECK (version > 0),
  object_path text NOT NULL UNIQUE,
  original_filename text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(original_filename)) BETWEEN 1 AND 255),
  mime_type text NOT NULL CHECK (mime_type IN ('application/pdf','image/jpeg','image/png')),
  byte_size bigint NOT NULL CHECK (byte_size BETWEEN 1 AND 10485760),
  sha256 text NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
  uploaded_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  uploaded_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  UNIQUE (receipt_id, version),
  UNIQUE (receipt_id, id)
);

CREATE INDEX pharmacy_goods_receipt_evidence_facility_receipt_idx
  ON public.pharmacy_goods_receipt_evidence(facility_id, receipt_id, version DESC);

ALTER TABLE public.pharmacy_goods_receipt_evidence ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public.pharmacy_goods_receipt_evidence
  FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.can_access_pharmacy_goods_receipt_evidence(
  _object_name text,
  _require_pending boolean
) RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  parts text[];
  path_facility uuid;
  path_receipt uuid;
  expected_facility uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RETURN false; END IF;
  IF _object_name IS NULL THEN RETURN false; END IF;
  parts := pg_catalog.string_to_array(_object_name,'/');
  IF pg_catalog.array_length(parts,1) <> 3
    OR parts[1] !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    OR parts[2] !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    OR parts[3] !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN false;
  END IF;
  path_facility := parts[1]::uuid;
  path_receipt := parts[2]::uuid;

  IF public.hms_current_user_is_test_user() THEN
    expected_facility := public.hms_test_facility_id();
  ELSE
    expected_facility := public.current_user_facility_id();
  END IF;
  IF expected_facility IS NULL OR path_facility IS DISTINCT FROM expected_facility
    OR NOT public.has_facility_access(uid,path_facility) THEN
    RETURN false;
  END IF;

  RETURN EXISTS (
    SELECT 1 FROM public.pharmacy_goods_receipts gr
    WHERE gr.id = path_receipt
      AND gr.facility_id = path_facility
      AND (NOT _require_pending OR (gr.status = 'pending' AND gr.posted_movement_id IS NULL))
  );
END;
$function$;

REVOKE ALL ON FUNCTION private.can_access_pharmacy_goods_receipt_evidence(text,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.can_access_pharmacy_goods_receipt_evidence(text,boolean) TO authenticated;

CREATE POLICY "pharmacy supplier evidence read"
ON storage.objects FOR SELECT TO authenticated
USING (
  bucket_id = 'pharmacy-supplier-evidence'
  AND private.can_access_pharmacy_goods_receipt_evidence(name,false)
);

CREATE POLICY "pharmacy supplier evidence upload"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'pharmacy-supplier-evidence'
  AND private.can_access_pharmacy_goods_receipt_evidence(name,true)
);

CREATE OR REPLACE FUNCTION public.register_pharmacy_goods_receipt_evidence(
  _receipt_id uuid,
  _evidence_id uuid,
  _original_filename text,
  _mime_type text,
  _byte_size bigint,
  _sha256 text
) RETURNS public.pharmacy_goods_receipt_evidence
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid;
  receipt public.pharmacy_goods_receipts;
  next_version integer;
  object_name text;
  result public.pharmacy_goods_receipt_evidence;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF public.hms_current_user_is_test_user() THEN
    fid := public.hms_test_facility_id();
  ELSE
    fid := public.current_user_facility_id();
  END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF _receipt_id IS NULL OR _evidence_id IS NULL
    OR pg_catalog.length(pg_catalog.btrim(COALESCE(_original_filename,''))) NOT BETWEEN 1 AND 255
    OR _mime_type IS NULL OR _mime_type NOT IN ('application/pdf','image/jpeg','image/png')
    OR _byte_size IS NULL OR _byte_size < 1 OR _byte_size > 10485760
    OR _sha256 IS NULL OR _sha256 !~ '^[0-9a-f]{64}
    RAISE EXCEPTION 'Supplier evidence metadata is invalid or outside the permitted file limits';
  END IF;

  SELECT * INTO receipt FROM public.pharmacy_goods_receipts
  WHERE id = _receipt_id AND facility_id = fid
  FOR UPDATE;
  IF NOT FOUND OR receipt.status <> 'pending' OR receipt.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Evidence can only be added to an unposted pending Goods Receipt';
  END IF;

  object_name := fid::text || '/' || receipt.id::text || '/' || _evidence_id::text;
  IF NOT EXISTS (
    SELECT 1 FROM storage.objects o
    WHERE o.bucket_id = 'pharmacy-supplier-evidence'
      AND o.name = object_name
      AND (o.owner = uid OR o.owner_id = uid::text)
      AND CASE WHEN COALESCE(o.metadata->>'size','') ~ '^[0-9]+
    RAISE EXCEPTION 'Uploaded supplier evidence object was not found at its receipt-bound path';
  END IF;

  SELECT COALESCE(MAX(e.version),0) + 1 INTO next_version
  FROM public.pharmacy_goods_receipt_evidence e
  WHERE e.receipt_id = receipt.id;

  INSERT INTO public.pharmacy_goods_receipt_evidence(
    id, facility_id, receipt_id, version, object_path, original_filename,
    mime_type, byte_size, sha256, uploaded_by
  ) VALUES (
    _evidence_id, fid, receipt.id, next_version, object_name,
    pg_catalog.btrim(_original_filename), _mime_type, _byte_size, _sha256, uid
  ) RETURNING * INTO result;
  RETURN result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_pharmacy_goods_receipt_evidence(
  _receipt_id uuid
) RETURNS SETOF public.pharmacy_goods_receipt_evidence
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF public.hms_current_user_is_test_user() THEN
    fid := public.hms_test_facility_id();
  ELSE
    fid := public.current_user_facility_id();
  END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.pharmacy_goods_receipts gr
    WHERE gr.id = _receipt_id AND gr.facility_id = fid
  ) THEN RAISE EXCEPTION 'Goods Receipt is not available in the active facility'; END IF;
  RETURN QUERY
  SELECT e.* FROM public.pharmacy_goods_receipt_evidence e
  WHERE e.receipt_id = _receipt_id AND e.facility_id = fid
  ORDER BY e.version DESC;
END;
$function$;

REVOKE ALL ON FUNCTION public.register_pharmacy_goods_receipt_evidence(uuid,uuid,text,text,bigint,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_pharmacy_goods_receipt_evidence(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_pharmacy_goods_receipt_evidence(uuid,uuid,text,text,bigint,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_pharmacy_goods_receipt_evidence(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
 THEN
    RAISE EXCEPTION 'Supplier evidence metadata is invalid or outside the permitted file limits';
  END IF;

  SELECT * INTO receipt FROM public.pharmacy_goods_receipts
  WHERE id = _receipt_id AND facility_id = fid
  FOR UPDATE;
  IF NOT FOUND OR receipt.status <> 'pending' OR receipt.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Evidence can only be added to an unposted pending Goods Receipt';
  END IF;

  object_name := fid::text || '/' || receipt.id::text || '/' || _evidence_id::text;
  IF NOT EXISTS (
    SELECT 1 FROM storage.objects o
    WHERE o.bucket_id = 'pharmacy-supplier-evidence'
      AND o.name = object_name
  ) THEN
    RAISE EXCEPTION 'Uploaded supplier evidence object was not found at its receipt-bound path';
  END IF;

  SELECT COALESCE(MAX(e.version),0) + 1 INTO next_version
  FROM public.pharmacy_goods_receipt_evidence e
  WHERE e.receipt_id = receipt.id;

  INSERT INTO public.pharmacy_goods_receipt_evidence(
    id, facility_id, receipt_id, version, object_path, original_filename,
    mime_type, byte_size, sha256, uploaded_by
  ) VALUES (
    _evidence_id, fid, receipt.id, next_version, object_name,
    pg_catalog.btrim(_original_filename), _mime_type, _byte_size, _sha256, uid
  ) RETURNING * INTO result;
  RETURN result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_pharmacy_goods_receipt_evidence(
  _receipt_id uuid
) RETURNS SETOF public.pharmacy_goods_receipt_evidence
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF public.hms_current_user_is_test_user() THEN
    fid := public.hms_test_facility_id();
  ELSE
    fid := public.current_user_facility_id();
  END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.pharmacy_goods_receipts gr
    WHERE gr.id = _receipt_id AND gr.facility_id = fid
  ) THEN RAISE EXCEPTION 'Goods Receipt is not available in the active facility'; END IF;
  RETURN QUERY
  SELECT e.* FROM public.pharmacy_goods_receipt_evidence e
  WHERE e.receipt_id = _receipt_id AND e.facility_id = fid
  ORDER BY e.version DESC;
END;
$function$;

REVOKE ALL ON FUNCTION public.register_pharmacy_goods_receipt_evidence(uuid,uuid,text,text,bigint,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_pharmacy_goods_receipt_evidence(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_pharmacy_goods_receipt_evidence(uuid,uuid,text,text,bigint,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_pharmacy_goods_receipt_evidence(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;

        THEN (o.metadata->>'size')::bigint = _byte_size ELSE false END
      AND o.metadata->>'mimetype' = _mime_type
  ) THEN
    RAISE EXCEPTION 'Uploaded supplier evidence object was not found at its receipt-bound path';
  END IF;

  SELECT COALESCE(MAX(e.version),0) + 1 INTO next_version
  FROM public.pharmacy_goods_receipt_evidence e
  WHERE e.receipt_id = receipt.id;

  INSERT INTO public.pharmacy_goods_receipt_evidence(
    id, facility_id, receipt_id, version, object_path, original_filename,
    mime_type, byte_size, sha256, uploaded_by
  ) VALUES (
    _evidence_id, fid, receipt.id, next_version, object_name,
    pg_catalog.btrim(_original_filename), _mime_type, _byte_size, _sha256, uid
  ) RETURNING * INTO result;
  RETURN result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_pharmacy_goods_receipt_evidence(
  _receipt_id uuid
) RETURNS SETOF public.pharmacy_goods_receipt_evidence
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF public.hms_current_user_is_test_user() THEN
    fid := public.hms_test_facility_id();
  ELSE
    fid := public.current_user_facility_id();
  END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.pharmacy_goods_receipts gr
    WHERE gr.id = _receipt_id AND gr.facility_id = fid
  ) THEN RAISE EXCEPTION 'Goods Receipt is not available in the active facility'; END IF;
  RETURN QUERY
  SELECT e.* FROM public.pharmacy_goods_receipt_evidence e
  WHERE e.receipt_id = _receipt_id AND e.facility_id = fid
  ORDER BY e.version DESC;
END;
$function$;

REVOKE ALL ON FUNCTION public.register_pharmacy_goods_receipt_evidence(uuid,uuid,text,text,bigint,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_pharmacy_goods_receipt_evidence(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_pharmacy_goods_receipt_evidence(uuid,uuid,text,text,bigint,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_pharmacy_goods_receipt_evidence(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
 THEN
    RAISE EXCEPTION 'Supplier evidence metadata is invalid or outside the permitted file limits';
  END IF;

  SELECT * INTO receipt FROM public.pharmacy_goods_receipts
  WHERE id = _receipt_id AND facility_id = fid
  FOR UPDATE;
  IF NOT FOUND OR receipt.status <> 'pending' OR receipt.posted_movement_id IS NOT NULL THEN
    RAISE EXCEPTION 'Evidence can only be added to an unposted pending Goods Receipt';
  END IF;

  object_name := fid::text || '/' || receipt.id::text || '/' || _evidence_id::text;
  IF NOT EXISTS (
    SELECT 1 FROM storage.objects o
    WHERE o.bucket_id = 'pharmacy-supplier-evidence'
      AND o.name = object_name
  ) THEN
    RAISE EXCEPTION 'Uploaded supplier evidence object was not found at its receipt-bound path';
  END IF;

  SELECT COALESCE(MAX(e.version),0) + 1 INTO next_version
  FROM public.pharmacy_goods_receipt_evidence e
  WHERE e.receipt_id = receipt.id;

  INSERT INTO public.pharmacy_goods_receipt_evidence(
    id, facility_id, receipt_id, version, object_path, original_filename,
    mime_type, byte_size, sha256, uploaded_by
  ) VALUES (
    _evidence_id, fid, receipt.id, next_version, object_name,
    pg_catalog.btrim(_original_filename), _mime_type, _byte_size, _sha256, uid
  ) RETURNING * INTO result;
  RETURN result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_pharmacy_goods_receipt_evidence(
  _receipt_id uuid
) RETURNS SETOF public.pharmacy_goods_receipt_evidence
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
  fid uuid;
BEGIN
  IF uid IS NULL OR NOT (
    public.has_role(uid,'admin') OR public.has_role(uid,'it_admin')
    OR public.has_role(uid,'pharmacist')
  ) THEN RAISE EXCEPTION 'Pharmacy role required'; END IF;
  IF public.hms_current_user_is_test_user() THEN
    fid := public.hms_test_facility_id();
  ELSE
    fid := public.current_user_facility_id();
  END IF;
  IF fid IS NULL OR NOT public.has_facility_access(uid,fid) THEN
    RAISE EXCEPTION 'An authorized active facility is required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.pharmacy_goods_receipts gr
    WHERE gr.id = _receipt_id AND gr.facility_id = fid
  ) THEN RAISE EXCEPTION 'Goods Receipt is not available in the active facility'; END IF;
  RETURN QUERY
  SELECT e.* FROM public.pharmacy_goods_receipt_evidence e
  WHERE e.receipt_id = _receipt_id AND e.facility_id = fid
  ORDER BY e.version DESC;
END;
$function$;

REVOKE ALL ON FUNCTION public.register_pharmacy_goods_receipt_evidence(uuid,uuid,text,text,bigint,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_pharmacy_goods_receipt_evidence(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_pharmacy_goods_receipt_evidence(uuid,uuid,text,text,bigint,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_pharmacy_goods_receipt_evidence(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
