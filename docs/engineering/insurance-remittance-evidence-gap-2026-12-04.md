# Insurance remittance evidence gap — 2026-12-04

## Purpose

Record the evidence required before implementing a payer remittance/settlement ledger for insurance claims. The goal is to avoid treating patient invoice payments as insurer remittances or marking claims paid without verified payer evidence.

## Read-only hosted findings

The connected Supabase project currently exposes these relevant relations:

- `insurance_claims`: claim header with invoice, patient, payer, claim number, claimed/approved/paid amounts, status, facility and insurer-company references.
- `insurance_cases`: patient policy/eligibility and authorization context.
- `insurance_companies`: payer directory and contact metadata.
- `insurance_service_tariffs`: payer-specific tariffs.
- `payments`: patient/invoice payment records with method, reference, received_by, status, paid_at and facility.
- `invoice_item_payments` and `billing_item_payments`: patient payment allocations to invoice items.

No dedicated payer remittance, remittance batch, claim payment allocation, insurer settlement, remittance attachment, or claim evidence relation was found in the inspected public schema. No matching storage bucket for claims, insurance, remittances or payments was found in the inspected bucket listing.

The only hosted insurance claim observed in aggregate inspection was a draft claim with zero paid amount. This small sample does not establish completeness of historical claims or payer transactions.

The existing `payments` relation is linked to invoices and patients, not directly to insurance claims or payer remittance batches. It must not be reused as a payer settlement source without verified payer-origin evidence and an explicit accounting model.

## Implementation gate

Before creating remittance tables or a claim settlement RPC, establish:

1. The actual payer remittance advice/ERA/EOB format and whether it is received as a file, portal download, API feed, or manual advice.
2. Evidence storage location, retention, access controls, and immutable file checksum/versioning.
3. A payer remittance batch identity and external payer reference, with idempotent import rules.
4. Line-level claim allocations, including partial payments, denials, contractual adjustments, patient responsibility, withholding, reversals and overpayments.
5. Reconciliation rules against claim number, payer, invoice, facility, currency, approved amount and service dates.
6. Dual-control review and approval requirements for imported/entered remittances.
7. Reversal/recoupment handling as compensating events rather than edits to posted allocations.
8. A clear distinction between patient payments, insurer remittances, contractual write-offs and adjustments.
9. Facility-level permissions and audit events for import, matching, review, posting and reversal.

## Current implementation state

The earlier candidate `20261204150000_lock_insurance_claim_paid_amount_to_settlement.sql` prevents client-supplied paid amounts and blocks direct transition to paid until verified insurer settlement exists. That candidate is not deployed.

The next implementation should start with the verified payer evidence format and accounting treatment. Until then, do not create a generic settlement table with guessed columns, do not map patient payments to claims, and do not post paid claim balances based solely on manual status changes.

## Safety and deployment

This is a source/evidence review only. No hosted schema, data, ACL, storage object, or migration ledger was changed. Production deployment remains blocked by the unresolved historical migration provenance and duplicate-version groups.
