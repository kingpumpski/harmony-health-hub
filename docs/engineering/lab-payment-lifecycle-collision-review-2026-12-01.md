# Laboratory catalogue, prescription payment lifecycle, and privilege-finalization collision review — 2026-12-01

## Scope

Read-only source review of four current-main migrations:

- `20260912200000_phase5_lab_catalogue_and_audit.sql`
- `20260912200000_prescription_payment_lifecycle_reconciliation.sql`
- `20260912250000_lab_direct_write_lockdown.sql`
- `20260912250000_reconciliation_finalization.sql`

No SQL was changed or executed. This is not a live database inspection.

## Timestamp 20260912200000 — separate features, with a shared audit dependency to preserve

The Phase 5 file establishes the lab test catalogue, links lab orders to catalogue items, adds structured lab result metadata, and creates/attaches patient audit logging. The prescription lifecycle file creates payment/dispensing synchronization triggers and reconciles existing paid prescriptions.

The two files have distinct primary purposes and no direct replacement relationship. Both must be retained. Their timestamp collision should be resolved through a reviewed forward-only identity/order plan, not by deleting one.

The lab catalogue migration's patient audit implementation is an early lineage: it stores full OLD/NEW patient row JSON, including DELETE snapshots, and the table uses `patient_id NOT NULL ... ON DELETE CASCADE`. Later audit-retention/privacy migrations materially change this contract. A canonical replay must therefore preserve the complete ordered audit evolution and verify exactly which audit trigger/function/table definition is active at the end. Do not treat the Phase 5 audit definition as the final privacy model.

## Timestamp 20260912250000 — privilege hardening is cumulative, not interchangeable

The lab direct-write lockdown revokes direct writes on lab orders/results, revokes selected RPC access from anon, and closes direct catalogue-link updates.

The reconciliation finalization migration repeats the laboratory write revokes and extends the boundary to emergency, theatre, transfusion, insurance, nursing, ward, medication administration, and prescription tables, while explicitly restoring authenticated SELECT grants. These are cumulative scopes. The second file is not a safe substitute for the first because it does not contain all of the first file's function-level revokes for anon or catalogue attachment RPC.

**Disposition:** retain both. Validate the resulting effective grants after the full ordered replay, including authenticated, anon, PUBLIC, service role, and function EXECUTE privileges. Confirm each UI write path uses an intended audited RPC before direct writes are revoked.

## Prescription payment lifecycle — reversal/void semantics need explicit coverage

The `sync_prescription_payment_status()` trigger is attached to `invoice_item_payments` for INSERT and UPDATE OF amount. It marks the linked prescription `paid` when the sum of allocations reaches the invoice item amount. The function has no DELETE event path and does not react to deletion/cascade of an allocation when a payment is reversed or removed.

The allocation table's payment FK is `ON DELETE CASCADE`. Therefore, if the application's permitted payment-reversal/void workflow deletes a payment row (or otherwise removes allocations), the allocations disappear but the prescription can remain `paid`. The migration also does not recalculate/revert a previously paid prescription when an allocation amount is reduced below the item amount. A downstream dispensing plan may then see stale payment state.

This is a **conditional workflow-integrity risk**, not proof that the application currently deletes payments. Before approving the lifecycle, establish the canonical payment immutability/reversal policy. If payments can be voided, deleted, refunded, or allocations reduced, add an explicit audited reversal path and recalculate prescription state on DELETE and relevant UPDATE events. If payment rows are immutable, enforce that invariant in database privileges/triggers and use compensating reversal records instead of deleting rows. Test partial payments, exact settlement, overpayment, amount correction, void/reversal, and already-dispensed prescriptions.

## Additional security and integrity checks

1. Confirm payment-allocation rows cannot be directly manipulated by untrusted authenticated users; current table RLS permits billing roles, so assess whether a controlled RPC-only write boundary is required.
2. Verify the payment row selected after insertion in `pay_selected_invoice_items` is unambiguously the row created by that call; selecting the latest row by invoice and `received_by` can be ambiguous under concurrent requests. Prefer `INSERT ... RETURNING id`.
3. Verify the item-allocation loop, invoice total, and service-order release are atomic and protected against concurrent double-payment. Exercise two simultaneous allocations against one invoice item.
4. Confirm the prescription sync trigger's lookup cannot bind a payment to an unrelated prescription through an incorrectly associated service-order `invoice_item_id`; validate invoice item source, patient, and invoice relationships.
5. Validate all post-lockdown write RPCs and role grants before removing direct table writes; include smoke tests for laboratory collection, result entry, approval, emergency/theatre/transfusion, nursing and medication administration.
6. Run clean bootstrap and existing-install upgrade separately in disposable databases; inspect final privilege state rather than assuming repeated REVOKE statements are sufficient.

## Disposition summary

- 20260912200000: **two distinct migrations to retain**; confirm ordered audit evolution.
- 20260912250000: **cumulative privilege hardening to retain**; neither file substitutes for the other.
- Prescription payment reversal: **conditional workflow-integrity risk** pending confirmation of immutable-payment policy and tests.
- No production database, hosted migration ledger, or SQL source was modified.
