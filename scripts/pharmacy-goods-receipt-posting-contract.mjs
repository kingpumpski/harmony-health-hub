import fs from 'node:fs';

const migration = fs.readFileSync(
  'supabase/migrations/20261204190000_add_pharmacy_goods_receipt_posting_workflow.sql',
  'utf8',
);
const cancellationMigration = fs.readFileSync(
  'supabase/migrations/20261204210000_add_pharmacy_goods_receipt_preposting_cancellation.sql',
  'utf8',
);
const cancellationContract = fs.readFileSync(
  'supabase/tests/database/pharmacy-goods-receipt-cancellation-contract.sql',
  'utf8',
);
const databaseContract = fs.readFileSync(
  'supabase/tests/database/pharmacy-goods-receipt-posting-contract.sql',
  'utf8',
);
const pharmacyPage = fs.readFileSync('src/pages/Pharmacy.tsx', 'utf8');

for (const needle of [
  'ADD COLUMN IF NOT EXISTS facility_id uuid',
  'ADD COLUMN IF NOT EXISTS posted_movement_id uuid',
  'CREATE OR REPLACE FUNCTION public.create_pharmacy_goods_receipt(',
  'CREATE OR REPLACE FUNCTION public.approve_pharmacy_goods_receipt(',
  'CREATE OR REPLACE FUNCTION public.reject_pharmacy_goods_receipt(',
  'CREATE OR REPLACE FUNCTION public.get_pharmacy_goods_receipts(',
  'SET search_path = \'\'',
  'public.current_user_facility_id()',
  'public.has_facility_access(uid, fid)',
  'receipt.received_by = uid',
  'The Goods Receipt creator cannot approve their own receipt',
  'FOR UPDATE',
  'UPDATE public.pharmacy_inventory',
  'INSERT INTO public.pharmacy_stock_movements',
  "'goods_receipt', receipt.id",
  'posted_movement_id = movement_id',
  'A rejection reason of at least ten characters is required',
  'Expiry date is required before stock can be received',
  'Expiry date is required before stock can be posted',
  "SET status = 'rejected'",
  'WHERE gr.facility_id = fid',
  'FROM PUBLIC, anon, authenticated',
  'TO authenticated',
]) {
  if (!migration.includes(needle)) {
    throw new Error('Goods Receipt migration missing: ' + needle);
  }
}

for (const needle of [
  'SELECT plan(20)',
  'Goods Receipt creation is pending-only and does not change stock',
  'Goods Receipt stock projection, movement ledger and receipt state post atomically',
  'Goods Receipt approval requires a different user from the creator',
  'Goods Receipt rejection requires a reason and never posts stock',
  'authenticated role uses RPCs instead of direct Goods Receipt table access',
]) {
  if (!databaseContract.includes(needle)) {
    throw new Error('Goods Receipt database contract missing: ' + needle);
  }
}

for (const needle of [
  'CREATE OR REPLACE FUNCTION public.cancel_pharmacy_goods_receipt(',
  'Only a pending, unposted Goods Receipt can be cancelled',
  'A cancellation reason of at least ten characters is required',
  "SET status = 'cancelled'",
  'cancellation_reason = pg_catalog.btrim(_reason)',
  'FROM PUBLIC, anon',
]) {
  if (!cancellationMigration.includes(needle)) throw new Error('Goods Receipt cancellation migration missing: ' + needle);
}
for (const needle of [
  'SELECT plan(8)',
  'cancellation never changes stock or alters the immutable movement ledger',
]) {
  if (!cancellationContract.includes(needle)) throw new Error('Goods Receipt cancellation database contract missing: ' + needle);
}
for (const needle of [
  "'goods-receipts'",
  "db.rpc('get_pharmacy_goods_receipts'",
  "db.rpc('create_pharmacy_goods_receipt'",
  "db.rpc('approve_pharmacy_goods_receipt'",
  "db.rpc('reject_pharmacy_goods_receipt'",
  "db.rpc('cancel_pharmacy_goods_receipt'",
  'cancelGoodsReceipt',
  "onClick={() => void cancelGoodsReceipt(receipt)}",
  "receipt.status === 'cancelled'",
  'Creating a receipt does not change stock',
  'Approve & post',
  'item.expiry_date && item.expiry_date >= new Date().toISOString().slice(0, 10)',
]) {
  if (!pharmacyPage.includes(needle)) {
    throw new Error('Goods Receipt UI missing: ' + needle);
  }
}

console.log('Pharmacy Goods Receipt workflow source contract passed');
