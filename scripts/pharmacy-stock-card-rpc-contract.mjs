import fs from 'node:fs';
import assert from 'node:assert/strict';

const migration = fs.readFileSync(
  'supabase/migrations/20261204180000_add_facility_scoped_pharmacy_stock_card_rpc.sql',
  'utf8',
);
const databaseContract = fs.readFileSync(
  'supabase/tests/database/pharmacy-stock-card-rpc-contract.sql',
  'utf8',
);
const pharmacyPage = fs.readFileSync('src/pages/Pharmacy.tsx', 'utf8');

for (const needle of [
  'CREATE OR REPLACE FUNCTION public.get_pharmacy_stock_card(',
  'RETURNS TABLE (',
  'LANGUAGE plpgsql',
  'STABLE',
  'SECURITY DEFINER',
  'SET search_path = \'\'',
  "public.has_role(uid, 'pharmacist')",
  'public.current_user_facility_id()',
  'public.has_facility_access(uid, active_facility)',
  'item_facility IS DISTINCT FROM active_facility',
  '_limit > 100',
  '_offset > 10000',
  'sum(sm.quantity_delta::bigint) OVER',
  'ORDER BY m.created_at DESC, m.id DESC',
  'FROM PUBLIC, anon',
  'TO authenticated',
]) {
  if (!migration.includes(needle)) {
    throw new Error('Stock card migration missing: ' + needle);
  }
}

for (const needle of [
  'SELECT plan(11)',
  'stock card RPC is SECURITY DEFINER',
  'stock card RPC pins an empty search_path',
  'stock card RPC is scoped to the authorized active facility',
  'stock card RPC bounds pagination',
  'stock card RPC returns running balance and supports date filtering',
]) {
  if (!databaseContract.includes(needle)) {
    throw new Error('Stock card database contract missing: ' + needle);
  }
}

for (const needle of [
  "db.rpc('get_pharmacy_stock_card_with_reversal_links'",
  'Stock movement card',
  'Most recent movements first',
  'Load older movements',
  'movement.balance_after',
  'movement.source_id.slice(0, 8)',
]) {
  if (!pharmacyPage.includes(needle)) {
    throw new Error('Pharmacy stock card UI missing: ' + needle);
  }
}

const reversalMigration = fs.readFileSync('supabase/migrations/20261205220000_add_pharmacy_stock_card_reversal_links.sql','utf8');
const reversalContract = fs.readFileSync('supabase/tests/database/pharmacy-stock-card-reversal-links-contract.sql','utf8');
for (const needle of [
  'get_pharmacy_stock_card_with_reversal_links', 'reverses_movement_id uuid',
  'reversed_by_movement_id uuid', 'hms_current_user_is_test_user',
  'hms_test_facility_id', 'sum(sm.quantity_delta::bigint) OVER',
  'reversal.reverses_movement_id = sm.id', 'SET search_path = \'\''
]) assert.ok(reversalMigration.includes(needle), 'Reversal-aware stock-card migration missing: ' + needle);
assert.ok(reversalContract.includes('SELECT plan(12)'), 'Reversal-link pgTAP plan must be 12');
assert.equal((reversalContract.match(/SELECT ok\(/g) ?? []).length, 12, 'Expected 12 reversal-link pgTAP assertions');
for (const needle of [
  "db.rpc('get_pharmacy_stock_card_with_reversal_links'",
  'movement.reverses_movement_id', 'movement.reversed_by_movement_id',
  'Request reversal', 'Reverses '
]) assert.ok(pharmacyPage.includes(needle), 'Reversal linkage UI missing: ' + needle);
console.log('Pharmacy stock card RPC, UI and reversal-link source contracts passed');

for (const needle of [
  "const [stockCardFrom, setStockCardFrom] = useState('')",
  "const [stockCardTo, setStockCardTo] = useState('')",
  "_from: fromBoundary, _to: toBoundary",
  'To date (inclusive, UTC)',
  'Export loaded rows (CSV)',
  'const exportStockCardCsv = () =>',
  'stockCardRows.map((movement) => columns.map((column) => escapeCsv(movement[column]))',
]) assert.ok(pharmacyPage.includes(needle), 'Stock-card filtering/export UI missing: ' + needle);
