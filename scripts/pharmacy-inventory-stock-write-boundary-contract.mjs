import fs from 'node:fs';

const migration = fs.readFileSync(
  'supabase/migrations/20261204160000_separate_pharmacy_inventory_metadata_from_stock_movements.sql',
  'utf8',
);
const page = fs.readFileSync('src/pages/Pharmacy.tsx', 'utf8');
const databaseContract = fs.readFileSync(
  'supabase/tests/database/pharmacy-inventory-stock-write-boundary-contract.sql',
  'utf8',
);

for (const needle of [
  'CREATE OR REPLACE FUNCTION public.create_pharmacy_inventory_item',
  'COALESCE(_stock_quantity, 0) <> 0',
  'expiry_date, stock_quantity, reorder_level, unit_price',
  '_expiry_date, 0, COALESCE(_reorder_level, 0)',
  'CREATE OR REPLACE FUNCTION public.update_pharmacy_inventory_item',
  'FOR UPDATE',
  '_stock_quantity IS DISTINCT FROM r.stock_quantity',
  'Stock quantity cannot be changed through inventory details',
  'REVOKE ALL ON FUNCTION public.create_pharmacy_inventory_item',
  'GRANT EXECUTE ON FUNCTION public.create_pharmacy_inventory_item',
  'REVOKE ALL ON FUNCTION public.update_pharmacy_inventory_item',
  'GRANT EXECUTE ON FUNCTION public.update_pharmacy_inventory_item',
  'REVOKE ALL PRIVILEGES ON TABLE public.pharmacy_inventory FROM PUBLIC, anon, authenticated',
  'GRANT SELECT ON TABLE public.pharmacy_inventory TO authenticated',
]) {
  if (!migration.includes(needle)) {
    throw new Error('Pharmacy stock write-boundary migration missing: ' + needle);
  }
}

for (const needle of [
  '_stock_quantity: editingInventoryId ? inventoryForm.stock_quantity : 0',
  'Current stock quantity',
  'readOnly aria-describedby="inventory-stock-help"',
  'New catalogue items start at zero',
  "db.rpc('update_pharmacy_inventory_item'",
  "db.rpc('create_pharmacy_inventory_item'",
]) {
  if (!page.includes(needle)) {
    throw new Error('Pharmacy inventory UI stock-boundary contract missing: ' + needle);
  }
}

for (const needle of [
  'SELECT plan(16)',
  'COALESCE(_stock_quantity, 0) <> 0',
  '_stock_quantity IS DISTINCT FROM r.stock_quantity',
  'NOT LIKE \'%stock_quantity = COALESCE(_stock_quantity%',
  'facility_id = v_facility',
  'authenticated pharmacy inventory table access is read-only',
  'anonymous role has no direct pharmacy inventory privileges',
  'facility-scoped pharmacy inventory read policy remains active',
]) {
  if (!databaseContract.includes(needle)) {
    throw new Error('Pharmacy inventory database contract missing: ' + needle);
  }
}

console.log('Pharmacy inventory stock-write boundary source contract passed');
