# Pharmacy next-phase readiness assessment — 2026-12-04

## Scope and safety boundary

This is a read-only assessment of the hosted Supabase project `ygqoptvezotdqhtimdkr` and the forward-only candidate work on `chore/forward-only-migration-governance`. It does not apply migrations, alter hosted storage, change ACLs, or modify production data.

The hosted project is behind the repository's candidate pharmacy workflows. At the time of inspection, its migration ledger still ended at `20261026141054`; the candidate stock movement, goods receipt posting, and stock-control migrations were not applied. Treat the findings below as observations about the hosted snapshot, not proof that candidate migrations are deployed.

## Findings

### 1. Inter-facility transfer needs an explicit destination-batch model

Hosted `pharmacy_inventory` is facility-attributed through nullable `facility_id`, and contains `catalogue_id`, `batch_number`, `expiry_date`, `brand_name`, `generic_name`, `strength`, `form`, `pack_size`, and stock quantity.

The hosted indexes include:
- `pharmacy_inventory_catalogue_idx` on `catalogue_id`.
- `pharmacy_inventory_facility_active_idx` on facility, active status and drug name.
- `pharmacy_inventory_facility_barcode_idx` on facility and barcode.
- A partial unique index for one active, unbatched base row per facility/catalogue.

There is no general uniqueness rule that safely identifies a destination batch for every source inventory row. A transfer implementation must not infer identity from drug name alone, nor silently merge stock into a different batch. Before coding the posting workflow, settle and enforce a matching/creation contract for destination batches, including catalogue identity, batch number, expiry date, unit/pack semantics, and handling of legacy rows with null catalogue or facility attribution.

The existing facility access helpers are present in the hosted database, but their exact definitions and the intended cross-facility authorization model must be reviewed before granting a sender visibility or posting rights at a receiving facility.

Required transfer lifecycle:
1. Sender creates a draft/request against a source-facility inventory batch.
2. An authorized sender confirms dispatch; source stock is reduced and a transfer-out movement is appended exactly once.
3. The transfer becomes in-transit and cannot be edited or re-dispatched.
4. An independently authorized receiver confirms the actual received quantity at the destination facility.
5. Destination stock and a transfer-in movement are posted atomically against the explicitly resolved destination batch.
6. Short receipt, damage, rejection, and lost-in-transit cases are reconciled through explicit exception/reversal records; never erase or rewrite the original movement.
7. Both facility histories expose the paired transfer and immutable movement references.

Do not implement a one-step source-to-destination stock mutation. Do not use service-role client access or grant direct table writes to bypass the workflow.

### 2. Supplier invoice evidence needs a dedicated private storage boundary

The hosted storage snapshot contains only two private buckets:
- `outside-lab`
- `patient-documents`

The existing object policies are scoped to patient-document paths or clinical staff access. They are not a suitable authorization boundary for supplier invoices, delivery notes, or pharmacy procurement evidence. No pharmacy supplier-evidence bucket was present at inspection.

Before adding evidence upload:
- Define pharmacy procurement roles and facility-scoped path ownership.
- Create a private, non-public bucket with bounded file size and an explicit MIME allowlist.
- Require a path structure that binds each object to a goods receipt and facility; verify the receipt and active facility in storage policies or a trusted upload RPC.
- Ensure read, upload, replace and delete permissions are distinct; posted evidence should be immutable or versioned rather than silently overwritten.
- Store object path, original filename, MIME type, byte size, checksum, uploader and upload timestamp in receipt-linked metadata.
- Ensure receipt cancellation/reversal retains evidence and audit lineage.
- Never reuse the patient-document or outside-lab buckets for procurement files.

### 3. Legacy facility attribution remains a transfer blocker

Earlier read-only inspection found five pharmacy inventory rows with null `facility_id`. These rows must remain excluded from facility-scoped transfers and stock posting until each row's ownership is supported by source evidence. Do not assign a default facility, infer from user context, or silently backfill.

## Next implementation sequence

1. Inspect the exact hosted definitions and grants for `current_user_facility_id()`, `has_facility_access(uuid,uuid)`, and any facility-membership/active-context tables. Document the supported sender/receiver authorization model.
2. Define destination batch identity and a safe explicit destination-item resolution/create workflow. Add tests for same catalogue/different batch, missing catalogue, duplicate batch candidates, different pack sizes, expired batches, and null facility attribution.
3. Implement transfer request, dispatch, receive, reject/short-receipt exception, and reversal records with maker-checker separation and idempotent paired movements.
4. Add the private pharmacy procurement evidence bucket and receipt-linked evidence metadata only after role/path authorization has been reviewed.
5. Add receipt cancellation before posting and controlled reversal after posting; never delete immutable movement rows.
6. Add stock-card filters and exports only after confirming the deployed movement schema and UI query contract.
7. Reconcile null-facility inventory records only from documented evidence.

## Verification status

- Hosted database checks in this assessment were read-only.
- No migration was applied.
- No storage bucket or policy was changed.
- No pgTAP or Node test was executed by this assessment.
- The candidate pharmacy workflow migrations remain unproven against the hosted project until a clean, authorized migration replay is available.


## Pre-post Goods Receipt cancellation — 2026-12-04

A forward-only candidate migration, `20261204210000_add_pharmacy_goods_receipt_preposting_cancellation.sql`, adds a controlled cancellation path. It is restricted to authenticated pharmacy roles with access to the active facility, locks the receipt row, requires a reason of at least ten characters, and accepts only pending receipts with no posted movement reference. It records the cancelling actor, timestamp and reason, while leaving inventory and the immutable stock movement ledger untouched.

The Pharmacy Goods Receipts UI exposes cancellation only alongside review actions for pending receipts and displays the recorded cancellation reason in history. Posted or rejected receipts cannot be cancelled through this RPC. A posted receipt must use a separately designed compensating reversal workflow; no movement is deleted or rewritten.

Verification remains source-level only. The pgTAP contract has eight assertions and has not been executed. The candidate migration is not applied to hosted Supabase.
