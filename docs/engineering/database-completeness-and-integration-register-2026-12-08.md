# Database completeness and integration register — 2026-12-08

## Scope and guardrails

Repository: `kingpumpski/harmony-health-hub`  
Review branch: `chore/forward-only-migration-governance`  
Review head: `1df127a5b3b48ae526951fdb09805fbb452920c5`  
Linked Supabase project: `ygqoptvezotdqhtimdkr`  
Database: PostgreSQL 17.6.1.166  
Review date: 2026-12-08

This is a read-only database and repository reconciliation checkpoint. No hosted DDL, DML, ACL, Auth, Storage, extension, function, or migration-ledger changes were made. No migration was applied, pushed, marked as applied, repaired, or reordered. Historical migration files remain immutable.

The purpose is to establish an evidence-backed completeness backlog. A missing object is not automatically permission to invent its shape: each new object must be justified by an existing HIMS workflow, its UI/API call sites, authorization model, accounting/clinical semantics, and a replayable migration path.

## 1. Current hosted database inventory

Read-only catalog inspection returned:

| Object | Hosted count |
|---|---:|
| Public application tables | 156 |
| Public views / materialized views | 0 / 0 |
| Public functions | 341 |
| Public RLS policies | 452 |
| Public non-internal triggers | 206 |
| Public constraints | 786 |
| Public indexes | 681 |
| Public sequences | 0 |
| Public enum/domain types | 1 |
| Tables with RLS enabled | 156 of 156 |
| Tables without a primary key | 0 |
| Unindexed foreign keys detected | 4 |

The four foreign keys without a supporting index are:
- `hr_employees.archived_by`
- `lab_result_attachments.uploaded_by`
- `lab_test_group_items.test_id`
- `lab_test_groups.created_by`

These are index candidates, not permission to add indexes blindly. Confirm query patterns, existing composite-index coverage, write overhead, and exact column order before adding a forward-only migration.

Five extensions are installed: `plpgsql`, `supabase_vault`, `pg_stat_statements`, `uuid-ossp`, and `pgcrypto`. The extension catalog advertises additional available extensions, including `pg_cron`, `pgmq`, `vector`, and `pg_partman`, but they are not installed. Do not install extensions merely to make the list look complete. Add one only when an approved feature has a defined operational need, supported version, access model, backup/restore implications, and tests.

The inventory confirms a substantial relational foundation. It does not establish that every clinical, financial, security, or workflow invariant is complete.

## 2. Migration alignment remains the first hard blocker

The hosted migration ledger contains 417 rows. Its latest version is `20261026141054_reconcile_lab_catalogue_sample_quantity_rpc`.

The governance branch contains 711 active SQL migration files. Sixty files have versions later than the latest hosted ledger version. The branch still has 21 duplicate timestamp groups covering 44 files. These facts mean the branch's later database work is not a deployable unit yet.

The duplicate version groups are:
`20260912003000`, `20260912010000`, `20260912021000`, `20260912024500`, `20260912162000`, `20260912200000`, `20260912250000`, `20260913180000`, `20260914140000`, `20260914150000`, `20260914170000`, `20260915170000`, `20260925200000`, `20260929100000`, `20260929103000`, `20260929150000`, `20260929200000`, `20260929203000`, `20260930012000`, `20261002130000`, and `20261002132500`.

Do not bulk-rename or delete these files to satisfy a filename check. Each group needs source-blob provenance, branch ancestry, SQL semantic comparison, dependency ordering, and clean replay evidence. The canonical September bootstrap source remains a separate provenance issue; the live schema must not be reverse-engineered and represented as the original historical SQL.

## 3. Domain completeness findings and required work

### A. Pharmacy stock accounting — repository candidate exists; hosted deployment is missing

The hosted schema has `pharmacy_inventory` and `pharmacy_goods_receipts`, but the read-only relation search found no `pharmacy_stock_movements`, stock-control request, reversal request, or supplier-evidence relation. The new stock-card and Goods Receipt RPCs are also absent from the hosted deployment.

The governance branch already stages a coherent candidate sequence:
1. Separate inventory metadata edits from quantity accounting.
2. Add an append-only, facility-bound stock movement ledger and explicit opening-balance snapshot.
3. Add bounded facility-scoped stock-card reads.
4. Add draft Goods Receipt creation and independently authorized atomic posting.
5. Add maker-checker stock adjustment, wastage, and expiry workflows.
6. Add pre-posting cancellation.
7. Add compensating stock movement reversals.
8. Add private supplier evidence, verified object metadata, and controlled cleanup.
9. Link reversals in the stock card.

Relevant candidate files begin at `20261204160000` and continue through `20261207100000`. Their presence in Git is not proof of clean replay or live deployment.

Before release, verify aggregate inventory quantity equals the sum of opening balances plus posted movement deltas for every attributable inventory item; unresolved NULL-facility legacy inventory must remain quarantined for evidence-backed reconciliation. Test duplicate receipt posting, concurrent approvals, concurrent dispense/POS, insufficient stock, expiry, reversal-of-reversal, evidence upload/registration failure, and cross-facility access. The full migration sequence and all callers must be deployed together; do not apply the ACL or quantity guard in isolation.

### B. Insurance remittance and settlement — hosted database has no settlement ledger

The hosted schema has claim and insurer master data, but no remittance batch, remittance line, claim settlement allocation, bank-credit verification, insurer receivable ledger, accounting journal, or bank reconciliation relation. The existing `payments` relation is patient/invoice oriented and must not be repurposed as payer settlement evidence.

The repository contains a fail-closed claim-paid guard and claim-event restoration candidate, but no complete verified payer settlement vertical slice. The required design must establish:
- payer advice/ERA/EOB source formats and immutable file provenance;
- batch and source-line idempotency;
- unresolved and reviewed claim matching;
- partial settlement, denial, contractual adjustment, recoupment, overpayment, refund, and reversal semantics;
- facility, insurer, patient, invoice, claim, and currency lineage;
- independent maker-checker approval;
- bank-credit verification separate from remittance advice;
- balanced accounting journals and reversal journals;
- auditability and reporting.

Do not create settlement tables with guessed currency or account codes. First approve the facility currency model and accounting interface, inspect the existing claim-event contract and storage configuration, then implement schema, storage policy, RPCs, import workflow, journal integration, and UI as one vertical slice. Claim paid totals must be derived from verified posted allocations, never manually supplied.

### C. Clinical workflow readiness — evaluator exists, persistence and server enforcement are incomplete

The branch checkpoint documents a pure clinical readiness evaluator and static contract coverage. It does not persist specialty-specific requirements or evidence, and it must not be treated as clinical authorization.

The next vertical slice must:
- version workflow configuration by facility and specialty;
- persist required/optional steps and prerequisite dependencies;
- link each step to authoritative clinical source records and versions;
- validate that evidence belongs to the same patient, encounter, and facility;
- reject missing, stale, ambiguous, superseded, or cross-facility evidence;
- re-evaluate readiness inside the authoritative submission/sign/close RPC under row locks;
- preserve clinical author, reviewer, signer, timestamp, document version, and audit lineage;
- test concurrency, amendment/reopen, and authorization boundaries.

Do not add a generic evidence table until the current encounter lifecycle RPC, clinical record sources, and document-version contract have been mapped. A browser-side evaluator may explain readiness but must never sign, close, or authorize a clinical action.

### D. Financial and billing foundations

The hosted schema has invoice, invoice-item, payment, tariff, claim, and billing workflow objects, but no general ledger, chart of accounts, journal, or bank reconciliation model was identified. Patient cash/mobile-money/card/bank-transfer receipts and payer remittances must remain distinct financial sources.

Before adding a general ledger, document the existing payment provider callbacks, idempotency keys, refund/void semantics, facility currency and rounding policy, tax/discount treatment, revenue recognition, receivable/payable mapping, period close, and audit requirements. Every journal must balance and be posted by a privileged server-side transaction with a compensating reversal path. Never manufacture account codes or backfill currency by inference.

### E. Database security and operational hygiene

Current Supabase advisor and catalog review reported:
- 313 public `SECURITY DEFINER` functions in total;
- 279 of those functions executable by `authenticated`, 310 executable by `service_role`, and none executable by `anon`;
- one mutable function search path (`public.ensure_updated_at`), which is a `SECURITY INVOKER` trigger helper rather than a `SECURITY DEFINER` RPC;
- a forward-only candidate remediation at `20261208120000_pin_ensure_updated_at_search_path.sql`, with an existing pgTAP contract at `supabase/tests/database/ensure_updated_at_search_path_contract.sql`.
- one duplicate index pair on `lab_result_attachments`;
- 12 tables with multiple permissive SELECT policies;
- four RLS initialization-plan warnings;
- leaked-password protection disabled in Auth settings.

All 156 public tables currently report RLS enabled. That is positive, but it does not prove correct row predicates or safe function entrypoints. The 279 SECURITY DEFINER findings must be reviewed function-by-function against intended RPC callers, role/facility checks, patient lineage, pinned search path, and explicit EXECUTE grants. Do not revoke all authenticated execution in bulk: some functions are intentional authenticated workflow APIs. Multiple permissive policies are OR-combined; inspect effective access before consolidating them. Review the duplicate index and add the four FK indexes only after validating actual workload.

The leaked-password protection setting is an Auth configuration item, not a SQL migration. It requires a separate configuration change plan and explicit approval; it was not changed in this review.

## 4. Required database engineering toolchain

The repository should maintain a reproducible, version-pinned PostgreSQL 17/Supabase-compatible verification lane containing:
- a disposable database for clean bootstrap and upgrade replay;
- Supabase CLI version and configuration recorded in CI;
- schema-only baseline export with provenance and checksum;
- migration identity and duplicate-version preflight;
- clean install and existing-environment upgrade lanes;
- pgTAP database contracts plus application/source contracts;
- catalog snapshots for relations, types, constraints, indexes, functions, triggers, policies, grants, and storage policies;
- generated TypeScript database types and drift checks;
- Supabase security/performance/health advisor snapshots;
- concurrency/idempotency tests for stock, billing, claims, and clinical transitions;
- backup/restore and point-in-time recovery validation;
- migration artifact retention and release evidence tied to the exact commit SHA.

The current Quality workflow is not equivalent to a successful PostgreSQL replay. CI must report these lanes separately and block release when database replay or pgTAP has not run successfully.

## 5. Ordered implementation gates

1. **Migration identity and provenance:** resolve the 21 timestamp collision groups and missing historical source provenance without modifying hosted history.
2. **Canonical bootstrap:** recover exact historical source where possible; otherwise design a separately named, provenance-backed new-environment bootstrap. Never impersonate the historical migration.
3. **Replay infrastructure:** run clean PostgreSQL 17 bootstrap, all database contracts, then a separate upgrade path against a disposable copy.
4. **Security reconciliation:** review SECURITY DEFINER exposure, search paths, policy OR semantics, grants, FK indexes, and Auth password protection.
5. **Pharmacy vertical slice:** validate the full candidate ledger/receipt/control/reversal/evidence workflow and UI callers under concurrency.
6. **Insurance vertical slice:** approve payer evidence, currency, and accounting contracts before implementing settlement posting.
7. **Clinical readiness vertical slice:** persist specialty requirements/evidence and enforce readiness inside server-authoritative clinical transitions.
8. **Financial accounting:** design and validate journals, bank reconciliation, cash/patient payment, payer remittance, refunds, and close controls as distinct workflows.
9. **Operational resilience:** verify backup/restore, audit retention, notification retry/dead-letter behavior, import idempotency, and observability.
10. **Release promotion:** only after all gates pass on the same commit, obtain explicit approval for the exact target environment and migration operation.

## 6. Release decision

**Production migration deployment remains blocked.** The live schema is substantially populated, but the hosted ledger is behind the repository candidates; the branch has 21 duplicate timestamp groups; pharmacy stock ledger and insurance settlement components are not deployed; and the clinical readiness persistence/server-enforcement slice remains incomplete.

This register is an engineering map, not authorization to mutate the hosted database. It does not authorize a migration apply, ledger repair, reset, merge, Auth setting change, Storage change, extension installation, or production DDL. Continue with source-level reconciliation and disposable replay first.
