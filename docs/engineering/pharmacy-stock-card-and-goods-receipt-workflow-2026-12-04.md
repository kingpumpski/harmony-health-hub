# Pharmacy stock-card and Goods Receipt workflow — 2026-12-04

Branch: `chore/forward-only-migration-governance`

## Stock-card read workflow

Migration: `20261204180000_add_facility_scoped_pharmacy_stock_card_rpc.sql`.

- Adds `get_pharmacy_stock_card(uuid,timestamptz,timestamptz,integer,integer)`.
- Uses SECURITY DEFINER with an empty search path and authenticated-only execution.
- Requires admin, IT-admin or pharmacist role and an authorized active facility.
- Rejects inventory rows outside the active facility and rows with unresolved facility attribution.
- Calculates running balances from the complete movement history before applying optional date filtering.
- Returns newest movements first, with bounded pagination (maximum 100 rows per call).
- Does not grant direct SELECT on the movement ledger.

The Pharmacy workspace now exposes a stock-card panel for each inventory row, showing movement type, signed quantity, balance after movement, source reference, timestamp and reason. The movement source UUID is shortened in the display.

## Goods Receipt workflow

Migration: `20261204190000_add_pharmacy_goods_receipt_posting_workflow.sql`.

- Adds facility attribution, reviewer metadata and a posted-movement reference to `pharmacy_goods_receipts`.
- Removes direct client table access; authenticated users use facility-scoped RPCs.
- Receipt creation validates the active facility, inventory ownership, positive quantity, non-negative unit cost and a recorded, non-expired batch expiry. It creates a pending receipt and does not change stock.
- Approval locks the receipt and inventory row, checks the facility and batch expiry, requires an approver different from the receipt creator, increases the stock projection, appends one `goods_receipt` movement and links the receipt to that movement in the same transaction.
- Repeating approval of an already approved and movement-linked receipt returns the existing receipt without adding stock again.
- Rejection requires a reason and never changes stock.
- Receipt reads are facility-scoped and bounded to 200 rows.

The Pharmacy workspace now has a Goods Receipts tab for pending receipt creation, review, approval/posting and rejection.

## Contracts

- Stock-card pgTAP: `supabase/tests/database/pharmacy-stock-card-rpc-contract.sql` (11 assertions).
- Stock-card Node source contract: `scripts/pharmacy-stock-card-rpc-contract.mjs`.
- Goods Receipt pgTAP: `supabase/tests/database/pharmacy-goods-receipt-posting-contract.sql` (20 assertions).
- Goods Receipt Node source contract: `scripts/pharmacy-goods-receipt-posting-contract.mjs`.
- Both source contracts are registered in `package.json` and the aggregate test chain.

## Remaining pharmacy controls

- No Goods Receipt cancellation workflow is included yet; pending receipts can be rejected.
- No supplier invoice/document upload or checksum evidence is attached yet.
- No separate receipt-line/batch table exists; each receipt references one existing facility inventory batch.
- Transfers, stock returns, wastage, expiry write-offs and controlled adjustments still need their own paired/compensating movements.
- The five previously identified inventory rows without facility attribution remain unresolved.
- No live stock movement or receipt history has been reconstructed. Opening balances remain explicitly labelled cutover snapshots.

## Validation and deployment boundary

All migrations and contracts remain source candidates. No pgTAP or Node tests have been executed in this environment, no clean replay has been completed, and no hosted Supabase schema/data/ACL has been changed. Production deployment remains blocked pending historical migration provenance recovery, duplicate-version resolution, disposable-database replay and full validation.
