# Insurance settlement and pharmacy stock-ledger readiness review — 2026-12-04

## Scope and safety boundary

This review continues the forward-only HIMS engineering work on the governance branch. It uses read-only inspection of the connected Supabase project `ygqoptvezotdqhtimdkr` and source inspection at branch head `5d1801045f24efe2a0a89d51250526b6d963fbaf`.

No schema, data, ACL, trigger, function, Auth setting, migration ledger, or storage object was changed. This document does not authorize a production migration. The historical migration inventory still blocks clean replay; all new SQL remains candidate-only until the complete chain can be validated in a disposable environment.

## 1. Insurance settlement: evidence model is not present yet

### Observed hosted model

- `insurance_claims` stores claim identity, payer, invoice, patient, claimed/approved/paid amounts, status, facility, and timestamps.
- The hosted database currently contains one claim, in `draft` status. This is only a point-in-time aggregate and is not evidence that all historic financial activity has been reconciled.
- `payments` is a patient/invoice payment table. Its columns include patient, invoice, amount, method/reference, receiver, status, paid timestamp, and facility. It has no insurance-claim, insurer, remittance-batch, or remittance-line key.
- The only foreign keys referencing `payments` found in this inspection are invoice-item allocation and patient-account-credit relations.
- No hosted base table matching insurer remittance, claim settlement, or claim-document storage was found, and no foreign key references `insurance_claims`.
- The current claim transition and financial-update RPCs previously inspected permit callers to provide `amount_paid`; the forward candidate `20261204150000_lock_insurance_claim_paid_amount_to_settlement.sql` closes that direct-write path and blocks the `paid` transition until verified settlement evidence exists. It depends on the candidate claim-event relation migration `20261204140000_restore_insurance_claim_event_relation.sql`.

### Required target design before implementing settlement RPCs

Do not treat a patient invoice payment as insurer remittance. Keep these separate accounting events.

1. **Remittance batch** — facility, payer/company, payer batch/reference, received date, currency, source document metadata, uploader, status, and immutable creation audit.
2. **Remittance line** — batch, claim, payer claim reference, adjudicated amount, paid amount, withheld/denied amount, adjustment reason/code, and original source-line identity.
3. **Evidence provenance** — durable storage object key plus checksum, media type, byte size, uploader, upload timestamp, and verification state. Do not store signed URLs as evidence identifiers.
4. **Allocation rules** — a line must resolve to a claim in the same facility and payer. Enforce currency and non-negative amounts, cap settlement allocations against approved/claim balances, and make source-line identity unique within a batch.
5. **Idempotency** — importing the same payer batch or source line twice must not double-post. Corrections must use explicit reversal/adjustment entries linked to the original line, not destructive edits.
6. **Posting** — only a verified, authorized posting RPC may append settlement entries and update the claim paid aggregate/status in one transaction. A claim becomes paid only when the verified settled total meets the applicable approved balance; partial remittance remains partially settled. Preserve overpayment, short-payment, denial, recovery, and reversal states as explicit reconciliation outcomes rather than silently clamping values.
7. **Authorization** — facility and payer scope must be asserted on every batch, line, evidence, and posting operation. Read access must be role- and facility-scoped; client-side direct DML must not own financial posting.
8. **Audit and reporting** — preserve source references, actor, timestamps, before/after totals, reversal links, and batch reconciliation totals. Reconcile batch totals to posted line totals and the accounting ledger before a batch can close.

### Next implementation gate

Before creating a settlement migration, inspect and specify the existing storage bucket policy model, file upload/download call sites, payer/company identity resolution, accounting journal integration, claim event contract, refund/reversal workflow, and all claim status consumers. Then implement schema + RPC + storage policy + UI/import workflow as one reviewed vertical slice with pgTAP, source contracts, and idempotency/replay tests. Do not repurpose `payments` or invent insurer settlement rows in it.

## 2. Pharmacy goods receipt and stock movement: current mutation paths are fragmented

### Observed hosted model

- `pharmacy_goods_receipts` has receipt metadata (inventory link, drug name, quantity, cost, supplier, invoice number, expiry, receiver, approver, status, and timestamps) but no facility attribution, no batch-lineage key, and no stock movement relation.
- The hosted table has an audit trigger only. It has no approval trigger and no `apply_goods_receipt()` function.
- The hosted receipt table currently has zero rows. Its direct privilege/RLS findings are documented in the preceding Goods Receipt review; broad client grants must not be removed in isolation while callers are still being replaced.
- `pharmacy_inventory` is an aggregate stock table. It has ten rows, five with NULL `facility_id`. These unattributed records must not be assigned to a facility by inference.
- The hosted schema has no immutable pharmacy stock-movement ledger or batch-level inventory relation.

### Identified stock mutation entrypoints

The connected database exposes the following stock-related SECURITY DEFINER RPCs to authenticated callers (anon execution was false in the inspected signatures):

| RPC | Current stock effect | Required treatment |
|---|---|---|
| `create_pharmacy_inventory_item` | Creates an inventory aggregate with an initial quantity | Replace initial quantity posting with a traceable opening/receipt movement; retain zero-stock catalogue setup |
| `update_pharmacy_inventory_item` | Directly overwrites `stock_quantity` | Remove quantity from metadata edit; route quantity changes through adjustment/receipt/issue movement RPCs |
| `add_global_medication_to_facility` | Creates zero-stock facility catalogue row | Keep as zero-stock setup only |
| `confirm_pharmacy_dispense` | Decrements stock after payment release and dispense confirmation | Append exactly one issue movement in the same transaction; preserve current idempotent plan-state gate |
| `confirm_pharmacy_pos_sale` | Decrements stock after payment release and POS confirmation | Append exactly one issue movement in the same transaction; preserve sale-state gate |
| `create_pharmacy_pos_sale` | Creates a pending sale and checks available stock, without decrementing | Keep as reservation/order creation; do not post a stock issue here |

The current Pharmacy UI edits `stock_quantity` in the general inventory form and sends it through `update_pharmacy_inventory_item`. The same form creates new inventory with an initial stock quantity. The UI also uses the existing RPCs for POS and dispensing. These callers mean that an ACL-only lock or a trigger that posts receipt stock would create inconsistent or duplicate inventory effects.

### Required target design

1. **Facility-owned receipt** — bind facility from the authenticated active facility at receipt creation; do not accept a client-supplied facility as authority.
2. **Receipt lifecycle** — draft/pending receipt lines with supplier document, invoice reference, product/batch, expiry, received quantity, and cost. Creation must not alter available stock.
3. **Approval** — a locked, idempotent RPC verifies facility, role, product, batch, expiry, quantity, and duplicate source-document/line keys. It appends one immutable receipt movement and updates the stock projection atomically.
4. **Stock movement ledger** — append-only records for opening balance, receipt, dispense, POS issue, transfer out/in, return, wastage, expiry, correction, and reversal. Include facility, inventory/batch, signed quantity, source type/id, actor, timestamp, reason, and reversal reference. Enforce unique source event per movement kind to prevent replay duplication.
5. **Projection consistency** — stock projection changes only through trusted movement RPCs. A reconciliation job/contract must prove that the aggregate equals the sum of valid movements for attributed stock. Do not silently repair mismatches.
6. **Batch lineage** — model each batch independently; enforce expiry and available quantity at batch level. A catalogue-level aggregate alone cannot guarantee FEFO or prevent dispensing from expired batches.
7. **Corrections** — no editing/deleting posted movements. Correct with linked compensating movements and reason.
8. **Legacy inventory** — the five NULL-facility rows require evidence-backed ownership resolution by the existing platform-superuser reconciliation process. Do not infer facility from supplier, user, or currently selected workspace.
9. **Cutover** — first introduce the ledger and compatibility RPCs, update every known mutation caller, prove parity in a disposable replay, reconcile opening balances under explicit evidence, then remove direct client DML and obsolete quantity-overwrite entrypoints. Never install a receipt trigger or revoke table access as a standalone patch.

### Next implementation gate

Inspect every SQL and application caller that changes `pharmacy_inventory.stock_quantity`, including imports, returns, transfers, and any edge functions. Verify every current function signature and exact ACL, then implement the movement ledger and its RPCs together with UI changes. Include concurrent dispensing tests, duplicate approval/replay tests, facility isolation, batch expiry/FEFO, compensating movement, and aggregate-to-ledger reconciliation before proposing deployment.

## 3. Shared acceptance gates

- Recover authoritative migration provenance and resolve all 21 duplicate historical migration-version groups; do not rename, delete, reorder, fabricate, or mark applied historical migrations to make replay pass.
- Run clean migration replay and legacy-schema compatibility against disposable databases only after inventory preflight is clean.
- Execute pgTAP and Node source contracts; source inspection alone is not a test pass.
- Verify every SECURITY DEFINER signature, owner, pinned search_path, ACL, role gate, facility assertion, and caller.
- Keep all candidate migrations unapplied to the connected hosted database until the user explicitly authorizes a deployment after clean preflight.
