import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';
import { buildCorsHeaders, handlePreflight } from '../_shared/cors.ts';

const BUCKET = 'pharmacy-supplier-evidence';
const MAX_BYTES = 10 * 1024 * 1024;
const ALLOWED_MIME = new Set(['application/pdf', 'image/jpeg', 'image/png']);
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const json = (body: unknown, status: number, cors: Record<string, string>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  });

const errorMessage = (error: unknown) =>
  error instanceof Error ? error.message : String(error);

Deno.serve(async (req) => {
  const preflight = handlePreflight(req);
  if (preflight) return preflight;
  const cors = buildCorsHeaders(req);

  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405, cors);

  try {
    const authorization = req.headers.get('Authorization');
    const bearerMatch = authorization?.match(/^Bearer\s+(\S+)$/i);
    if (!bearerMatch) {
      return json({ error: 'Authentication required' }, 401, cors);
    }
    const token = bearerMatch[1];
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
    if (!supabaseUrl || !anonKey) {
      console.error('Supplier evidence verifier is missing Supabase public configuration');
      return json({ error: 'Evidence verification is temporarily unavailable' }, 503, cors);
    }

    const userClient = createClient(supabaseUrl, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${token}` } },
    });
    const { data: authData, error: authError } = await userClient.auth.getUser(token);
    if (authError || !authData.user) return json({ error: 'Authentication required' }, 401, cors);

    const body = await req.json().catch(() => null);
    const receiptId = typeof body?.receiptId === 'string' ? body.receiptId : '';
    const evidenceId = typeof body?.evidenceId === 'string' ? body.evidenceId : '';
    const facilityId = typeof body?.facilityId === 'string' ? body.facilityId : '';
    const originalFilename = typeof body?.originalFilename === 'string' ? body.originalFilename.trim() : '';
    const mimeType = typeof body?.mimeType === 'string' ? body.mimeType : '';
    const byteSize = Number(body?.byteSize);

    if (![receiptId, evidenceId, facilityId].every((value) => UUID.test(value))
      || originalFilename.length < 1 || originalFilename.length > 255
      // eslint-disable-next-line no-control-regex -- reject ASCII control characters in untrusted filenames
      || /[\u0000-\u001f\u007f]/.test(originalFilename)
      || !ALLOWED_MIME.has(mimeType)
      || !Number.isSafeInteger(byteSize) || byteSize < 1 || byteSize > MAX_BYTES) {
      return json({ error: 'Supplier evidence metadata is invalid or outside the permitted file limits' }, 400, cors);
    }

    // The authenticated Storage client enforces the private bucket's facility,
    // receipt-path and pharmacy-role read policy before any bytes are processed.
    const objectPath = `${facilityId}/${receiptId}/${evidenceId}`;
    const { data: file, error: downloadError } = await userClient.storage.from(BUCKET).download(objectPath);
    if (downloadError || !file) {
      console.warn('Supplier evidence object could not be read under caller policy', downloadError?.message);
      return json({ error: 'Uploaded evidence is not accessible for verification' }, 403, cors);
    }
    if (file.size !== byteSize || file.size < 1 || file.size > MAX_BYTES) {
      return json({ error: 'Uploaded evidence size does not match the submitted metadata' }, 422, cors);
    }
    if (file.type && file.type !== mimeType) {
      return json({ error: 'Uploaded evidence MIME type does not match the submitted metadata' }, 422, cors);
    }

    const digest = await crypto.subtle.digest('SHA-256', await file.arrayBuffer());
    const sha256 = Array.from(new Uint8Array(digest))
      .map((byte) => byte.toString(16).padStart(2, '0'))
      .join('');

    // This authenticated RPC independently checks active facility, receipt state,
    // object owner, Storage metadata, and version sequencing before registration.
    const { data: evidence, error: registerError } = await userClient.rpc(
      'register_pharmacy_goods_receipt_evidence',
      {
        _receipt_id: receiptId,
        _evidence_id: evidenceId,
        _original_filename: originalFilename,
        _mime_type: mimeType,
        _byte_size: byteSize,
        _sha256: sha256,
      },
    );
    if (registerError || !evidence) {
      console.warn('Supplier evidence registration rejected', registerError?.message);
      return json({ error: 'Evidence verification succeeded, but receipt registration was rejected' }, 422, cors);
    }

    return json({ ok: true, version: evidence.version }, 200, cors);
  } catch (error) {
    console.error('Supplier evidence verification failed', errorMessage(error));
    return json({ error: 'Supplier evidence verification failed' }, 500, cors);
  }
});
