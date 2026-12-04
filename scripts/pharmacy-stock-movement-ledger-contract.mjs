import fs from 'node:fs';

const migration = fs.readFileSync(
  'supabase/migrations/20261204170000_create_pharmacy_stock_movement_ledger.sql',
  'utf8',
);
const dispense = fs.readFileSync(
  'supabase/tests/database/pharmacy-stock-movement-ledger-contract.sql',
  'utf8',
);
const pharmacyPage = fs.readFileSync('src/pages/Pharmacy.tsx', 'utf8');
const importEdge = fs.readFileSync('supabase/functions/admin-bulk-import/index.ts', 'utf8');

for (const needle of [
  'CREATE TABLE public.pharmacy_stock_movements',
  'UNIQUE (source_type, source_id, inventory_id)',
  'CHECK (quantity_delta <> 0)',
  'ALTER TABLE public.pharmacy_stock_movements ENABLE ROW LEVEL SECURITY',
  'FROM PUBLIC, anon, authenticated, service_role',
  'LOCK TABLE public.pharmacy_inventory IN SHARE ROW EXCLUSIVE MODE',
  "'legacy_opening_balance'",
  'CREATE TRIGGER pharmacy_stock_movement_validate_facility',
  'CREATE TRIGGER pharmacy_stock_movement_append_only',
  'CREATE TRIGGER pharmacy_inventory_facility_movement_history_guard',
  'Inventory facility cannot be reassigned after stock movement history exists',
  'CREATE OR REPLACE FUNCTION public.confirm_pharmacy_dispense(_plan_id uuid)',
  'INSERT INTO public.pharmacy_stock_movements',
  "'dispensing_plan', p.id",
  'so.related_entity_id IS DISTINCT FROM p.prescription_id',
  'p.prepared_quantity IS NULL OR p.prepared_quantity <= 0',
  'IF result.quantity IS NULL OR result.quantity <= 0 THEN',
  'opening_balance',
  'ON CONFLICT (source_type, source_id, inventory_id) DO NOTHING',
  'CREATE OR REPLACE FUNCTION public.confirm_pharmacy_pos_sale(_sale_id uuid)',
  "'pos_sale', result.id",
  'SET search_path = \'\'',
]) {
  if (!migration.includes(needle)) {
    throw new Error('Pharmacy stock movement migration missing: ' + needle);
  }
}

for (const needle of [
  'SELECT plan(19)',
  'opening balances and stock issue movements reconcile to the inventory projection',
  'dispense confirmation appends one source-linked movement in its transaction',
  'POS confirmation appends one source-linked movement in its transaction',
  'stock movement update and delete operations are blocked',
  'inventory facility attribution is immutable after movement history exists',
  'anonymous role has no non-row-level stock movement privileges',
  'authenticated role has no non-row-level stock movement privileges',
]) {
  if (!dispense.includes(needle)) {
    throw new Error('Pharmacy stock movement database contract missing: ' + needle);
  }
}

for (const needle of [
  'readOnly aria-describedby="inventory-stock-help"',
  '_stock_quantity: editingInventoryId ? inventoryForm.stock_quantity : 0',
]) {
  if (!pharmacyPage.includes(needle)) {
    throw new Error('Pharmacy stock metadata boundary missing: ' + needle);
  }
}
if (!importEdge.includes('if (qty !== 0) throw new Error')) {
  throw new Error('Bulk import must not bypass the zero-stock catalogue boundary');
}

console.log('Pharmacy stock movement ledger source contract passed');
