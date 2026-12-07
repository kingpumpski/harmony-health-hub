import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';

const migration = readFileSync('supabase/migrations/20261205210000_add_pharmacy_goods_receipt_supplier_evidence.sql','utf8');
const verifier = readFileSync('supabase/functions/verify-pharmacy-supplier-evidence/index.ts','utf8');
const cleanupMigration = readFileSync('supabase/migrations/20261207100000_allow_owner_cleanup_of_unregistered_pharmacy_evidence.sql','utf8');
const cleanupTest = readFileSync('supabase/tests/database/pharmacy-goods-receipt-supplier-evidence-cleanup-contract.sql','utf8');
for (const token of [
  "'pharmacy-supplier-evidence'", 'public', '10485760',
  "ARRAY['application/pdf','image/jpeg','image/png']",
  'pharmacy_goods_receipt_evidence','private.can_access_pharmacy_goods_receipt_evidence',
  'hms_current_user_is_test_user','hms_test_facility_id',
  "gr.status = 'pending'", 'storage.objects', "o.metadata->>'size'",
  "o.metadata->>'mimetype'", 'o.owner = uid', 'MAX(e.version)',
  'register_pharmacy_goods_receipt_evidence','get_pharmacy_goods_receipt_evidence',
  'FROM PUBLIC, anon, authenticated, service_role','SET search_path = \'\''
]) assert.ok(migration.includes(token), `Missing supplier-evidence safeguard: ${token}`);

assert.equal((migration.match(/\$function\$/g) ?? []).length, 6, 'Expected three balanced SECURITY DEFINER function bodies');
assert.ok(migration.includes("OR _sha256 !~ '^[0-9a-f]{64}$' THEN"), 'SHA-256 metadata must be format-validated');
assert.ok(migration.includes("AND (o.owner = uid OR o.owner_id = uid::text)"), 'Only the uploading authenticated user may register the object');
assert.ok(migration.includes("THEN (o.metadata->>'size')::bigint = _byte_size"), 'Actual Storage object size must match registration metadata');
assert.ok(migration.includes("AND o.metadata->>'mimetype' = _mime_type"), 'Actual Storage MIME metadata must match registration metadata');
assert.ok(migration.trim().endsWith('COMMIT;'), 'Migration must terminate cleanly without appended SQL fragments');

const receiptMigration = readFileSync('supabase/migrations/20261204190000_add_pharmacy_goods_receipt_posting_workflow.sql','utf8');
assert.ok(receiptMigration.includes('facility_id uuid') && receiptMigration.includes('posted_movement_id'),
  'Supplier evidence must depend on facility-scoped, posted Goods Receipts');

const test = readFileSync('supabase/tests/database/pharmacy-goods-receipt-supplier-evidence-contract.sql','utf8');
assert.ok(test.includes('SELECT plan(17)'), 'pgTAP plan must match its 17 assertions');
assert.equal((test.match(/SELECT (?:has_|ok\()/g) ?? []).length, 17, 'Expected 17 pgTAP assertions');

const pharmacyUi = readFileSync('src/pages/Pharmacy.tsx','utf8');
for (const token of [
  "pharmacy-supplier-evidence",
  'get_pharmacy_goods_receipt_evidence', 'Attach invoice / delivery note',
  'Create secure link', 'Refresh secure link', 'Secure links expire after five minutes', 'verify-pharmacy-supplier-evidence', 'byteSize',
  'unregistered upload was safely removed'
]) assert.ok(pharmacyUi.includes(token), `Missing supplier-evidence UI contract: ${token}`);

for (const token of [
  "req.headers.get('Authorization')", "auth.getUser(token)",
  String.raw`authorization?.match(/^Bearer\\s+(\\S+)$/i)`, "const token = bearerMatch[1]",
  String.raw`/[\\u0000-\\u001f\\u007f]/.test(originalFilename)`,
  "SUPABASE_ANON_KEY", 'storage.from(BUCKET).download(objectPath)',
  "crypto.subtle.digest('SHA-256'", "file.size !== byteSize",
  "register_pharmacy_goods_receipt_evidence", "_sha256: sha256",
  "mimeType", "MAX_BYTES", "return json({ ok: true"
]) assert.ok(verifier.includes(token), `Missing server-side evidence verification safeguard: ${token}`);
assert.ok(!pharmacyUi.includes('crypto.subtle.digest'), 'Browser must not be the trusted checksum source');
assert.ok(!pharmacyUi.includes('register_pharmacy_goods_receipt_evidence'), 'Browser must register evidence only through the verifier');

for (const token of [
  'private.can_cleanup_pharmacy_goods_receipt_evidence',
  'o.owner = uid', 'o.owner_id = uid::text',
  'NOT EXISTS', 'public.pharmacy_goods_receipt_evidence',
  'ON storage.objects FOR DELETE TO authenticated',
  'FROM PUBLIC, anon', 'SET search_path = \'\''
]) assert.ok(cleanupMigration.includes(token), `Missing orphan cleanup safeguard: ${token}`);
assert.ok(cleanupTest.includes('SELECT plan(5)'), 'Cleanup pgTAP plan must be five');
assert.equal((cleanupTest.match(/SELECT ok\(/g) ?? []).length, 5, 'Expected five cleanup pgTAP assertions');
assert.ok(pharmacyUi.includes(".from('pharmacy-supplier-evidence').remove([objectPath])"), 'UI must attempt policy-limited cleanup after verifier failure');
assert.ok(pharmacyUi.includes('unregistered upload was safely removed'), 'UI must report safe orphan cleanup');

console.log('Pharmacy Goods Receipt supplier-evidence source, server verification, cleanup and UI contracts passed.');
