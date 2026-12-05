# Insurer remittance and settlement readiness — 2026-12-05

## Read-only hosted findings

The current hosted schema has an insurer master table and an insurance-claim aggregate, but it does not yet contain a complete remittance or settlement ledger.

- `insurance_claims` has claim/invoice/patient/payer/facility references, claimed and approved amounts, an `amount_paid` aggregate, and lifecycle status.
- `insurance_companies` provides insurer identity and contact/master data.
- `invoice_items` contains `insurance_charge`, `top_up`, and facility attribution; `invoices` contains `insurance_covered`.
- `payments` is patient-oriented: it requires `patient_id`, and its optional invoice reference is set NULL on invoice deletion. It has no insurer, remittance batch, claim allocation, payer bank credit, or remittance-line relationship.
- The hosted table inventory contains no insurer remittance, insurer settlement, accounting journal, general ledger, or bank reconciliation tables. `insurance_claim_events` is also not present in the hosted schema snapshot; a restoration migration is staged in the repository but not deployed.
- Hosted `healthcare_facilities` has no currency field. The claims, invoices, invoice items and patient payments inspected also have no currency column.
- `insurance_claims.facility_id`, `invoices.facility_id`, and `invoice_items.facility_id` are nullable in the hosted schema. Claim/invoice/patient consistency therefore needs to remain a strict posting precondition, not an assumption.
- The repository candidate `20261204150000_lock_insurance_claim_paid_amount_to_settlement.sql` prevents caller-supplied paid-amount changes and rejects a direct transition to `paid`. It currently does not connect to a deployed settlement ledger; the rejection is intentionally fail-closed until verified settlement posting exists.

The hosted claim table currently contains one draft claim in the point-in-time inspection. This is not evidence that there are no historic claims or insurer receipts outside the inspected table.

## Required design before a settlement migration

### 1. Remittance batch and source evidence

Create a payer- and facility-bound remittance batch with:
- insurer/company, facility, payer remittance reference, remittance date, received currency, stated total and bank-credit reference;
- import source, file checksum, uploader, upload timestamp, verification actor/time and status;
- duplicate protection on insurer + facility + payer reference, with explicit handling for corrected/reissued statements.

Use a dedicated private insurer-remittance evidence bucket. Do not reuse patient-document, outside-lab or pharmacy supplier-evidence buckets. Imported files are immutable versions; a replacement is a new version linked to the prior batch evidence.

### 2. Unmatched remittance lines

Preserve the source line exactly as imported and normalize payer claim number, member reference, service period, billed amount, approved amount, paid amount, adjustment amount, denial code and currency into typed fields.

A line must remain unmatched until a user resolves it to an insurer, facility and claim. Do not match solely by patient name, member number, amount or approximate date. Store match method, confidence/evidence, reviewer and explicit override reason.

### 3. Claim allocation and settlement

- One remittance line can be allocated only to a claim belonging to the same insurer and facility, with validated claim/invoice/patient lineage.
- Support partial payments and multiple remittances for a claim.
- Enforce currency equality; do not silently convert currencies or add a currency to legacy numeric totals without a migration/backfill policy.
- Lock the claim and remittance line during allocation. Enforce cumulative posted allocations not exceeding the approved amount or the verified remittance-line paid amount, with explicit treatment of payer overpayments and underpayments.
- Posting is idempotent by remittance line/allocation identity.
- Claim `amount_paid` is derived from verified, posted allocations; it is not a manually editable amount.
- A claim can enter `paid` only when the verified posted allocation total satisfies the approved claim balance under an explicit rounding/tolerance policy. Partial allocations keep it partially settled.
- Corrections, reversals, refunds and chargebacks are append-only compensating records with maker-checker review; never rewrite posted allocations.

### 4. Bank verification and accounting

A remittance advice is not proof that funds reached the facility. Separate:
- payer remittance advice;
- bank credit evidence and reconciliation;
- claim-level settlement allocation;
- accounting journal posting.

The hosted schema has no chart of accounts, journal, bank reconciliation or insurer receivable ledger. Do not invent account codes or post an unbalanced journal. Define the accounting interface and facility currency configuration first; then post balanced entries atomically through a dedicated accounting service/RPC and reconcile reversals with compensating journal entries.

### 5. Authorization and audit

Require facility-scoped Accounts/Insurance roles, independent maker-checker approval for final verification/posting, and explicit cross-facility access rules for central finance. Direct client DML remains closed; clients use authenticated workflow RPCs. Audit every import, match, override, allocation, bank verification, posting, reversal and export with actor, facility, timestamp and before/after state references.

## Implementation gate

No insurer settlement migration, storage bucket, claim amount update, journal posting or hosted data mutation was performed during this assessment. The next implementation step is a reviewed currency/receivable/accounting contract and an isolated database replay after the historical migration baseline is reconciled. The existing patient `payments` table must not be repurposed for insurer remittances.
