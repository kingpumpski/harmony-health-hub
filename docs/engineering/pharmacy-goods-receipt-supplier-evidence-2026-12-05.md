# Pharmacy Goods Receipt supplier evidence — 2026-12-05

## Scope and hosted findings

A read-only inspection found only two private Storage buckets: `patient-documents` and `outside-lab`. Their existing policies are scoped to patient records and clinical roles. Neither bucket is appropriate for supplier invoices or delivery notes; this candidate creates a dedicated private bucket and leaves both existing buckets and their policies unchanged.

The hosted Goods Receipt table does not yet have the facility/posting columns introduced by the staged Goods Receipt workflow migration. This evidence migration therefore depends on the candidate `20261204190000_add_pharmacy_goods_receipt_posting_workflow.sql` and is not independently deployable to the current hosted schema.

## Candidate behavior

`20261205210000_add_pharmacy_goods_receipt_supplier_evidence.sql` adds:

- A private `pharmacy-supplier-evidence` bucket, capped at 10 MiB per file and restricted to PDF, JPEG and PNG.
- A facility- and receipt-bound object path: `facility UUID / receipt UUID / evidence UUID`.
- A versioned evidence metadata table containing filename, MIME type, byte size, SHA-256, uploader and timestamp.
- Storage SELECT and INSERT policies only. No UPDATE or DELETE policy is created; objects are not overwritten.
- A private SECURITY DEFINER authorization helper that checks pharmacy role, active facility, receipt ownership and pending state for uploads. Test identities are explicitly bound to TEST-0001 before any facility bypass.
- Registration RPC that verifies the uploaded object exists at the exact receipt-bound path, validates metadata and serializes version allocation by locking the receipt.
- Facility-scoped metadata listing RPC. Direct client table access is revoked.

New versions create new immutable objects and metadata rows. Posted/rejected/cancelled receipts cannot receive additional evidence. Existing evidence remains readable by authorized pharmacy staff after posting.

## Verification and deployment boundary

A 16-assertion pgTAP contract is staged. The Pharmacy Goods Receipts UI now accepts PDF/JPEG/PNG evidence on pending receipts, calculates a client-side SHA-256 digest, uploads to the dedicated bucket without overwrite, registers a version through the RPC, lists version metadata and generates five-minute signed links for authorized viewing. The database verifies the uploaded object's recorded size, MIME type and uploader against the submitted metadata. The digest itself is client-supplied and is not independently recomputed by PostgreSQL; a trusted server-side checksum verifier remains a production-hardening item. A source contract is registered in the main and migration-parity test chains. Static and pgTAP tests have not yet been executed. The migration has not been applied; no bucket, Storage policy, metadata table, function, or hosted row was changed.

The broader migration provenance and clean-replay blockers remain active. Do not deploy this candidate until the complete migration chain is reconciled and a disposable clean replay passes.

## Server-side checksum verification — 2026-12-07

Supplier evidence upload now delegates verification and metadata registration to the authenticated Edge Function `verify-pharmacy-supplier-evidence`.

- The function validates the caller's JWT with Supabase Auth and accepts only bounded UUID, filename, MIME and size inputs.
- It downloads the just-uploaded object through the caller's authenticated Storage client, so the existing private-bucket read policy and facility/receipt path checks still apply.
- It verifies the downloaded byte count and computes SHA-256 from the actual downloaded bytes using Web Crypto on the server.
- It then calls the existing authenticated `register_pharmacy_goods_receipt_evidence` RPC with the server-computed digest. The database continues to verify uploader ownership, Storage metadata, active facility, receipt state and version assignment.
- No service-role key or privileged bypass is used by this function. JWT verification is explicitly enabled in `supabase/config.toml`.
- The browser no longer computes or supplies the trusted digest.

This closes the client-supplied-checksum trust gap. It does not yet close the separate orphan-object cleanup gap if verification or registration fails after the Storage upload. No production function was deployed; this remains a repository candidate pending migration provenance, clean replay and approved deployment.
