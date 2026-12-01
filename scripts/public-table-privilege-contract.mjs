import assert from 'node:assert/strict';
import fs from 'node:fs';

const migrationPath = 'supabase/migrations/20261201100000_harden_public_table_privilege_defaults.sql';
const testPath = 'supabase/tests/database/public_table_privilege_contract.sql';
const migration = fs.readFileSync(migrationPath, 'utf8');
const databaseTest = fs.readFileSync(testPath, 'utf8');

const requiredMigrationContracts = [
  'REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM anon',
  'REVOKE TRUNCATE, REFERENCES, TRIGGER, MAINTAIN',
  'REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM anon',
  'ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public',
  'ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public',
  'REVOKE ALL ON TABLES FROM anon',
  'REVOKE TRUNCATE, REFERENCES, TRIGGER, MAINTAIN ON TABLES FROM authenticated',
  'REVOKE ALL ON SEQUENCES FROM anon',
  'REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC',
  'REVOKE EXECUTE ON FUNCTIONS FROM anon',
  'REVOKE EXECUTE ON FUNCTIONS FROM authenticated',
];

for (const token of requiredMigrationContracts) {
  assert.ok(migration.includes(token), `Privilege-hardening migration is missing: ${token}`);
}

assert.match(migration, /^BEGIN;/m, 'Privilege changes must be transactional');
assert.match(migration, /^COMMIT;/m, 'Privilege changes must commit transactionally');
assert.match(databaseTest, /SELECT plan\(8\);/, 'Database contract must declare all eight assertions');
assert.match(databaseTest, /SELECT \* FROM finish\(\);/, 'Database contract must finish pgTAP assertions');
assert.ok(!/GRANT\s+ALL\s+ON\s+ALL\s+TABLES/i.test(migration), 'Migration must not introduce broad table grants');

console.log('[public-table-privilege-contract] existing and future public table, sequence, and function privileges are hardened');
