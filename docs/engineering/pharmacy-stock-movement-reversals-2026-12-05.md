# Pharmacy posted stock-movement reversals — 2026-12-05

## Design

Posted Goods Receipts and approved stock-control movements can be corrected only through a new compensating movement. The original movement remains immutable.

The forward-only candidate migration `20261205200000_add_pharmacy_stock_movement_reversals.sql` adds:

- A `reverses_movement_id` self-reference on the movement ledger, protected by a unique partial index so an original movement can have at most one compensating reversal.
- A facility-scoped reversal request table with maker-checker actor and timestamp fields, exact quantity delta, reason, status and posted movement reference.
- Request, approve, reject and bounded list RPCs restricted to authenticated pharmacy roles.
- Source-lineage checks against the original Goods Receipt or stock-control request, including the source row's approved status and exact posted movement reference.
- An exact full reversal of the original movement quantity; partial reversals are intentionally unsupported in this first version.
- Inventory locking and a non-negative stock guard before posting.
- Atomic inventory update, append-only compensating movement insertion and request approval linkage.
- Rejection with a reason and independent reviewer; rejection does not alter stock.

The supported original movement types are `goods_receipt`, `adjustment`, `wastage` and `expiry`, with their source types restricted to `goods_receipt` and `stock_control_request`. Dispensing and POS movements are deliberately excluded until their clinical, payment and return workflows are designed together.

## Important behavior

- Requesting a reversal does not change stock.
- The requester cannot approve or reject their own request.
- The approval RPC is idempotent for an already approved request.
- A second reversal is blocked both by request uniqueness and the ledger's unique original-movement link.
- If the original positive receipt quantity is no longer available, approval fails and leaves stock unchanged; the operator must reconcile the remaining balance rather than create negative stock.
- The original Goods Receipt or stock-control request is not rewritten to pretend it never happened. The stock card shows the original and compensating entries.

## Verification

The migration and 18-assertion pgTAP contract are repository candidates. A Node source contract is registered for static verification. Neither test has been executed in this work session. The hosted Supabase database has not been changed; the candidate stock ledger and upstream workflows are not deployed there.

## Pharmacy UI integration

The Pharmacy page now exposes a dedicated Stock reversals tab. Eligible posted movements in the stock card offer a request action; the UI calls the request RPC and does not write reversal tables directly. The tab lists requests, exact reversal quantities, reasons, decisions and posted movement references. The requester is hidden from pending review actions in the UI, while the database independently enforces maker-checker. The stock card labels reversal movements and refreshes after approval.

## Remaining work

1. Add integration tests against a clean disposable database covering duplicate requests, maker-checker, source-lineage mismatch, insufficient remaining stock, concurrent approval and atomic rollback.
2. Improve the stock-card linkage display with explicit original and compensating movement IDs once the stock-card RPC exposes the self-reference in its return contract.
3. Do not deploy until migration provenance and clean replay gates are resolved.
