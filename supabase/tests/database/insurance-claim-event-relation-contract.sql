BEGIN;
SELECT plan(10);

SELECT has_table('public','insurance_claim_events','insurance claim event relation exists');

SELECT has_column('public','insurance_claim_events','claim_id','claim events retain claim lineage');
SELECT has_column('public','insurance_claim_events','event_type','claim events retain event type');
SELECT has_column('public','insurance_claim_events','from_status','claim events retain prior status');
SELECT has_column('public','insurance_claim_events','to_status','claim events retain resulting status');
SELECT has_column('public','insurance_claim_events','actor_id','claim events retain actor attribution');

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.insurance_claim_events'::regclass
      AND contype='f'
      AND conkey = ARRAY[(SELECT attnum FROM pg_attribute WHERE attrelid='public.insurance_claim_events'::regclass AND attname='claim_id')]
      AND confrelid='public.insurance_claims'::regclass
  ),
  'claim event rows are linked to an existing insurance claim'
);

SELECT ok(
  to_regclass('public.idx_claim_events_claim') IS NOT NULL,
  'claim event history has a claim/time lookup index'
);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='public.insurance_claim_events'::regclass),
  'claim event history has row-level security enabled'
);

SELECT ok(
  has_table_privilege('authenticated','public.insurance_claim_events','SELECT')
  AND NOT has_table_privilege('authenticated','public.insurance_claim_events','INSERT')
  AND NOT has_table_privilege('authenticated','public.insurance_claim_events','UPDATE')
  AND NOT has_table_privilege('authenticated','public.insurance_claim_events','DELETE')
  AND NOT has_table_privilege('anon','public.insurance_claim_events','SELECT')
  AND NOT has_table_privilege('anon','public.insurance_claim_events','INSERT'),
  'authenticated users have read-only access and anonymous users have no access'
);

SELECT * FROM finish();
ROLLBACK;
