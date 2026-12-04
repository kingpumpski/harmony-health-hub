# Pharmacy stock movement ledger — engineering review

Date: 2026-12-04  
Branch: `chore/forward-only-migration-governance`

## Objective

Introduce an auditable stock movement ledger without changing the current stock projection or inventing historical receipt/dispensing records. All stock quantity changes must be recorded in the same database transaction as the corresponding workflow state transition.

## Verified hosted behaviour

Read-only inspection of the connected Supabase project established:

- `pharmacy_inventory` is the current stock projection.
- The current `confirm_pharmacy_dispense(uuid)` and `confirm_pharmacy_pos_sale(uuid)` SECURITY DEFINER RPCs decrement stock under row locks.
- `create_pharmacy_inventory_item(...)` and `add_global_medication_to_facility(uuid)` create catalogue rows; the latter initializes quantity to zero.
- The metadata update RPC currently accepts a stock quantity argument; a preceding candidate makes that field immutable in the metadata path.
- A separate legacy RPC assigns facility attribution to unassigned inventory. It does not alter quantity.
- Existing stock movement history is not available as a trusted source. Five inventory rows were previously observed without facility attribution; their destination facilities remain unresolved.
- No Goods Receipt posting workflow has been verified in the hosted database.

No hosted data or schema was changed during this inspection.

## Candidate implementation

Migration: `20261204170000_create_pharmacy_stock_movement_ledger.sql`.

1. Creates `pharmacy_stock_movements` with non-zero signed quantity deltas, movement types, facility attribution, actor, reason, and source identity.
2. Adds uniqueness on `(source_type, source_id, inventory_id)` to prevent duplicate postings for a workflow source and item.
3. Enables RLS and revokes all direct table privileges from PUBLIC, anon, authenticated, and service_role. Trusted SECURITY DEFINER workflow functions append rows.
4. Locks the inventory table and snapshots each non-zero current balance as an explicit `opening_balance` movement. The source is labelled as a cutover snapshot; no prior supplier invoice, receipt, batch movement, or dispenser action is fabricated.
5. Adds a trigger requiring movement facility attribution to match the current inventory item facility.
6. Adds an append-only trigger. Corrections must be represented by compensating movements.
7. Prevents inventory facility reassignment after any movement history exists. A future transfer must be represented as paired source/destination movements, not an update to the item's facility.
8. Extends dispensing and POS confirmation RPCs so stock decrement and movement append occur in the same transaction. Both operations retain authenticated-only execute access and pinned empty search paths.
9. Dispensing confirmation validates patient, prescription, service-order, inventory and active-facility linkage before posting. POS confirmation locks the sale and stock item and requires an active-facility released service order.

The preceding candidate `20261204160000_separate_pharmacy_inventory_metadata_from_stock_movements.sql` makes catalogue setup zero-stock only, removes quantity editing from the metadata path, and narrows direct inventory table access to authenticated reads.

## Important limitations and next work

- This is a cutover opening balance, not historical reconstruction. Existing balances remain as-is; their earlier transaction provenance is unknown.
- The ledger is not yet exposed in a stock-card UI or read-only reporting RPC.
- Goods Receipt creation, approval, rejection, cancellation, supplier invoice linkage, batch-level receipt lines, and posting are not yet implemented.
- Dispensing and POS are the only confirmed quantity-decrement workflows in this tranche. Future adjustments, returns, wastage, expiry, transfers and Goods Receipt posting must append movements atomically.
- A facility reassignment of an inventory item after movement history exists must be blocked or represented as a transfer; the existing legacy assignment RPC therefore needs a later guard before this ledger is used operationally.
- The five previously observed unassigned inventory rows must not be attributed without source evidence.
- No opening balance has been created in the hosted database; the snapshot exists only in the unapplied migration candidate.

## Contracts and validation

- pgTAP: `supabase/tests/database/pharmacy-stock-movement-ledger-contract.sql`, 19 assertions.
- Node source contract: `scripts/pharmacy-stock-movement-ledger-contract.mjs`.
- The source contract is registered in `package.json` and the aggregate npm test chain.

The contracts have not been executed. No clean replay has been completed. This migration is a source candidate only and has not been deployed. Do not apply it to the hosted database until the historical migration baseline is reconciled, the full chain is replayed in a disposable database, all contracts pass, and the remaining caller/ACL review is complete.
