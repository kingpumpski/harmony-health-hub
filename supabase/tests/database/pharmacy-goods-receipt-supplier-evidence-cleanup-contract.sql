BEGIN;
SELECT plan(5);
SELECT ok(EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='pharmacy supplier evidence uploader cleanup' AND cmd='DELETE'),'supplier evidence cleanup policy is present');
SELECT ok((SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid='private.can_cleanup_pharmacy_goods_receipt_evidence(text)'::regprocedure),'cleanup helper is SECURITY DEFINER with empty search_path');
SELECT ok(pg_get_functiondef('private.can_cleanup_pharmacy_goods_receipt_evidence(text)'::regprocedure) LIKE '%o.owner = uid%' AND pg_get_functiondef('private.can_cleanup_pharmacy_goods_receipt_evidence(text)'::regprocedure) LIKE '%o.owner_id = uid::text%','cleanup helper requires object ownership');
SELECT ok(pg_get_functiondef('private.can_cleanup_pharmacy_goods_receipt_evidence(text)'::regprocedure) LIKE '%NOT EXISTS%' AND pg_get_functiondef('private.can_cleanup_pharmacy_goods_receipt_evidence(text)'::regprocedure) LIKE '%pharmacy_goods_receipt_evidence%','cleanup helper protects registered evidence from deletion');
SELECT ok(pg_get_functiondef('private.can_cleanup_pharmacy_goods_receipt_evidence(text)'::regprocedure) LIKE '%can_access_pharmacy_goods_receipt_evidence%' AND pg_get_functiondef('private.can_cleanup_pharmacy_goods_receipt_evidence(text)'::regprocedure) LIKE '%true%','cleanup is limited to authorized pending receipt paths');
SELECT * FROM finish();
ROLLBACK;
