-- Permit an uploader to remove only their own unregistered supplier-evidence
-- object after a failed verification attempt. Registered evidence is immutable.
BEGIN;

CREATE OR REPLACE FUNCTION private.can_cleanup_pharmacy_goods_receipt_evidence(
  _object_name text
) RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  uid uuid := auth.uid();
BEGIN
  IF uid IS NULL OR _object_name IS NULL
    OR NOT private.can_access_pharmacy_goods_receipt_evidence(_object_name,true) THEN
    RETURN false;
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM storage.objects o
    WHERE o.bucket_id = 'pharmacy-supplier-evidence'
      AND o.name = _object_name
      AND (o.owner = uid OR o.owner_id = uid::text)
      AND NOT EXISTS (
        SELECT 1
        FROM public.pharmacy_goods_receipt_evidence e
        WHERE e.object_path = o.name
      )
  );
END;
$function$;

REVOKE ALL ON FUNCTION private.can_cleanup_pharmacy_goods_receipt_evidence(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.can_cleanup_pharmacy_goods_receipt_evidence(text)
  TO authenticated;

CREATE POLICY "pharmacy supplier evidence uploader cleanup"
ON storage.objects FOR DELETE TO authenticated
USING (
  bucket_id = 'pharmacy-supplier-evidence'
  AND private.can_cleanup_pharmacy_goods_receipt_evidence(name)
);

NOTIFY pgrst, 'reload schema';
COMMIT;
