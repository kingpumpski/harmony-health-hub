# Pharmacy stock-write containment — 2026-12-04

## Scope

This forward-only candidate closes two known ways to create or alter pharmacy stock outside a controlled stock-movement workflow: inventory metadata RPCs and the administrative bulk-import path. It is an interim containment measure, not a stock-ledger implementation.

Branch: `chore/forward-only-migration-governance`.

## Evidence and findings

Read-only hosted catalog inspection confirmed:

- `pharmacy_inventory` has an operational audit trigger.
- The authenticated and anonymous roles had no direct INSERT, UPDATE, or DELETE privileges, but both retained direct SELECT, TRUNCATE, TRIGGER, REFERENCES, and MAINTAIN privileges.
- `service_role` has explicit operational table privileges.
- The Pharmacy UI used `create_pharmacy_inventory_item` and `update_pharmacy_inventory_item` for catalogue/metadata work while sending `stock_quantity` as an editable field.
- The bulk import Edge Function routed pharmacy rows through `create_pharmacy_inventory_item`, but its input allowed a non-zero quantity. The import UI described this as opening stock.
- `add_global_medication_to_facility` already creates zero-stock catalogue entries.
- Dispensing and POS confirmation still decrement the aggregate stock quantity through their workflow RPCs. These paths are not yet backed by an immutable movement ledger.

## Candidate changes

Migration `20261204160000_separate_pharmacy_inventory_metadata_from_stock_movements.sql`:

1. Preserves the existing inventory create/update RPC signatures, SECURITY DEFINER mode, empty search_path, role checks, facility scoping, and authenticated execute grants.
2. Makes inventory catalogue creation zero-stock only.
3. Locks the existing facility-owned inventory row before metadata updates and rejects any attempted change to its stock quantity.
4. Removes stock quantity from the metadata UPDATE statement.
5. Revokes all direct table privileges from PUBLIC, anon, and authenticated, then restores authenticated SELECT only. Explicit service_role grants remain untouched.

Application/import changes:

- Pharmacy UI displays current quantity as read-only and submits the existing quantity unchanged for metadata edits; new catalogue rows submit zero.
- Admin Data Import validates pharmacy stock quantity as zero before upload.
- The bulk-import normalization helper rejects non-zero pharmacy quantities.
- The Edge Function independently rejects non-zero pharmacy quantities, so a client-side bypass cannot import opening stock.
- The sample import row now demonstrates zero-stock catalogue setup.

Contracts:

- Added pgTAP file `supabase/tests/database/pharmacy-inventory-stock-write-boundary-contract.sql` (15 assertions).
- Added Node source contract `scripts/pharmacy-inventory-stock-write-boundary-contract.mjs`.
- Registered the source contract in `package.json` and the aggregate test chain.
- Extended `scripts/bulk-import-regression.mjs` to cover rejection of non-zero pharmacy opening stock and acceptance of zero-stock catalogue import.

## Stock movement ledger candidate

A follow-on candidate migration, `20261204170000_create_pharmacy_stock_movement_ledger.sql`, now establishes an append-only `pharmacy_stock_movements` relation.

- It snapshots every non-zero existing inventory balance as an explicitly labelled `legacy_opening_balance`; it does not invent historic receipt documents or actors.
- The snapshot includes unattributed rows with a NULL facility, preserving their unknown ownership rather than assigning a facility.
- It enforces unique source-event/inventory identity, non-zero quantity deltas, facility equality with the inventory item, and append-only movement rows.
- It replaces the dispense and POS confirmation RPC bodies without changing their signatures, role/facility checks, SECURITY DEFINER mode, or pinned search_path. Each stock decrement and corresponding movement insert occur in the same transaction.
- It grants no direct table access to anon, authenticated, or service_role. The ledger is not yet exposed through a client read API.

Added a 16-assertion pgTAP contract and a Node source contract, registered in the aggregate test chain. Neither has been executed yet.

## Deliberate non-goals and remaining risks

- The movement ledger now records cutover opening balances and dispense/POS issues, but batch-level lineage and the full receipt/return/transfer/reversal workflows are not yet implemented.
- Dispensing and POS now append matching movement rows in their server-authoritative RPC transactions; concurrent and replay behavior still requires database contract execution in a disposable environment.
- Goods Receipt approval/posting is not yet implemented.
- The five inventory records without facility attribution remain unresolved and must be reconciled only with source evidence.
- This migration does not alter existing stock quantities or claim to reconcile historical balances.
- The direct table ACL change does not change SECURITY DEFINER function ACLs or the service_role grants.

## Validation and deployment status

The migration and tests are source candidates only. The pgTAP and Node contracts have not been executed, clean migration replay has not been completed, and no migration has been applied to the connected hosted database. No pharmacy data, function definitions, table privileges, or stock balances were changed in the hosted project.

Before deployment, validate the entire migration chain in a disposable database, execute all database/source contracts, inspect the generated function ACLs, and verify that the UI and bulk-import callers remain compatible. Production deployment remains blocked by the unresolved historical migration provenance and duplicate-version groups.
