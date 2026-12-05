# Pharmacy stock-card reversal linkage — 2026-12-05

The existing stock-card RPC has a published return shape and the original movement table is intentionally not directly readable by clients. Rather than dropping/recreating the existing RPC or changing its signature, this forward-only candidate adds `get_pharmacy_stock_card_with_reversal_links`.

The new facility-scoped, authenticated-only RPC preserves the original stock-card pagination and date-range semantics, calculates running balances across the complete movement history, and adds both `reverses_movement_id` and `reversed_by_movement_id`. It explicitly binds test identities to TEST-0001 before resolving ordinary active-facility context.

The Pharmacy UI now uses the new RPC and displays the exact original movement ID on the compensating row and the reversal movement ID on the original row. The same stock card exposes the reversal-request action only for eligible posted Goods Receipt and stock-control source movements. The original stock-card RPC remains unchanged for compatibility.

A 12-assertion pgTAP contract is staged. The migration depends on the stock movement ledger and reversal migrations. It has not been applied to the hosted database, and tests have not been executed. Historical migration reconciliation and clean replay remain deployment blockers.
