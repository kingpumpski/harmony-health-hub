BEGIN;
SELECT plan(18);
SELECT has_column('public','pharmacy_stock_movements','reverses_movement_id','movement stores original reversal link');
SELECT ok(EXISTS (
  SELECT 1 FROM pg_indexes WHERE schemaname='public'
    AND indexname='pharmacy_stock_movements_one_reversal_uidx'
),'one reversal per original movement is enforced');
SELECT has_table('public','pharmacy_stock_reversal_requests','reversal request table exists');
SELECT has_column('public','pharmacy_stock_reversal_requests','original_movement_id','request references original movement');
SELECT has_column('public','pharmacy_stock_reversal_requests','posted_movement_id','request links compensating movement');
SELECT has_function('public','create_pharmacy_stock_reversal_request',ARRAY['uuid','text'],'request RPC exists');
SELECT has_function('public','approve_pharmacy_stock_reversal_request',ARRAY['uuid'],'approval RPC exists');
SELECT has_function('public','reject_pharmacy_stock_reversal_request',ARRAY['uuid','text'],'rejection RPC exists');
SELECT has_function('public','get_pharmacy_stock_reversal_requests',ARRAY['integer'],'facility read RPC exists');
SELECT ok(NOT has_table_privilege('anon','public.pharmacy_stock_reversal_requests','SELECT'),'anon cannot read reversal requests');
SELECT ok(NOT has_table_privilege('authenticated','public.pharmacy_stock_reversal_requests','INSERT'),'authenticated cannot directly insert requests');
SELECT ok(NOT has_table_privilege('authenticated','public.pharmacy_stock_reversal_requests','UPDATE'),'authenticated cannot directly update requests');
SELECT ok(NOT has_table_privilege('authenticated','public.pharmacy_stock_reversal_requests','DELETE'),'authenticated cannot directly delete requests');
SELECT ok(has_function_privilege('authenticated','public.approve_pharmacy_stock_reversal_request(uuid)','EXECUTE'),'authenticated can call approval RPC');
SELECT ok(NOT has_function_privilege('anon','public.approve_pharmacy_stock_reversal_request(uuid)','EXECUTE'),'anon cannot approve reversals');
SELECT ok(NOT has_function_privilege('anon','public.create_pharmacy_stock_reversal_request(uuid,text)','EXECUTE'),'anon cannot request reversals');
SELECT ok((SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc
  WHERE oid='public.approve_pharmacy_stock_reversal_request(uuid)'::regprocedure),
  'approval RPC is SECURITY DEFINER with empty search_path');
SELECT ok((SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc
  WHERE oid='public.create_pharmacy_stock_reversal_request(uuid,text)'::regprocedure),
  'request RPC is SECURITY DEFINER with empty search_path');
SELECT * FROM finish();
ROLLBACK;
