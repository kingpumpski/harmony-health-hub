# Pharmacy stock-control workflow — 2026-12-04

Migration: `20261204200000_add_pharmacy_stock_control_workflow.sql`.

- Adds facility-owned stock-control requests for adjustments, wastage and expiry write-offs.
- Requests do not change stock. The creator records a non-zero quantity delta and a reason.
- Wastage and expiry requests must reduce stock. Expiry write-offs additionally require an expired batch.
- A different authorized pharmacy user must approve or reject the request.
- Approval locks the request and inventory row, prevents negative stock, updates the inventory projection and appends exactly one immutable movement in the same transaction.
- Repeated approval of an already posted request returns its existing record without posting a second movement.
- Rejection requires a reason and does not change stock.
- Direct client table privileges are revoked; authenticated users use facility-scoped RPCs with bounded reads.

Contracts:
- pgTAP: `supabase/tests/database/pharmacy-stock-control-workflow-contract.sql` (14 assertions).
- Node source contract: `scripts/pharmacy-stock-control-workflow-contract.mjs`.

The Pharmacy UI is connected to these RPCs through a dedicated Stock control tab. Authorized pharmacy users can submit requests, inspect the facility-scoped review history, approve requests created by another user, or reject them with a reason. The source contract checks both database safeguards and UI wiring. No migration or test has been applied/executed against hosted Supabase. Transfers, supplier evidence, receipt cancellation and reconciliation of legacy unassigned stock remain separate follow-up work.
