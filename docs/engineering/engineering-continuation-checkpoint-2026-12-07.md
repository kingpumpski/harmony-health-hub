# Engineering continuation checkpoint — 2026-12-07

## Scope and safety

Repository: `kingpumpski/harmony-health-hub`  
Working branch: `chore/forward-only-migration-governance`  
Connected Supabase project: `ygqoptvezotdqhtimdkr`  
Observation date: 2026-12-07

This checkpoint records a read-only review of the hosted database and the existing forward-only candidate migrations. No hosted schema, row, ACL, function, Auth setting, Storage object, or migration-ledger change was made. No migration was applied, repaired, marked as applied, or pushed.

## 1. Hosted migration and deployment state

A fresh catalog query returned:

| Measure | Result |
|---|---:|
| Hosted migration rows | 417 |
| Latest hosted migration | `20261026141054` |
| `pharmacy_stock_movements` | absent |
| `pharmacy_stock_control_requests` | absent |
| `pharmacy_goods_receipt_evidence` | absent |
| `pharmacy_stock_reversal_requests` | absent |
| Goods Receipt creation RPC | absent |
| Pharmacy stock-card RPC | absent |
| Insurer remittance batch relation | absent |

All newer pharmacy and insurance candidates below remain repository-only. The historical migration identity/provenance and duplicate-version gates still block production deployment.

## 2. Insurance reconciliation context

The hosted `public.get_insurance_claim_reconciliation_context(uuid[])` definition was read directly. It has an admin/accountant role gate, a pinned empty search path, and authenticated/service-role execution, but the live query does not independently constrain claim rows by facility or enforce claim/invoice/patient facility lineage. The UI supplies claim IDs from its operational workspace, but that caller-side filter is not an authorization boundary for a callable SECURITY DEFINER RPC.

The branch already contains:

- `20261204100000_scope_insurance_claim_reconciliation_context_to_facility.sql`
- `scripts/insurance-claim-reconciliation-context-facility-contract.mjs`
- `supabase/tests/database/insurance_claim_reconciliation_context_facility_contract.sql`

The candidate adds claim/invoice/patient lineage checks, facility access inside the RPC, test-user exclusion from the global-admin branch, facility-matched eligible-insurer fallback, and invoice-item patient/facility lineage. The pgTAP contract declares 13 assertions. This is a candidate review only; neither the SQL contract nor the Node contract was executed during this checkpoint.

Before this candidate can be considered ready, validate it against the intended central-admin/accountant facility policy and the exact invoice-item legacy-nullability contract in a disposable PostgreSQL 17 replay. Do not deploy it independently of the shared test-facility helper correction on which its behavior relies.

## 3. Pharmacy stock and Goods Receipt vertical slice

The branch contains a substantially broader candidate workflow than the hosted database:

1. `20261204160000_separate_pharmacy_inventory_metadata_from_stock_movements.sql` — zero-stock catalogue setup and metadata-only edits; quantity changes are rejected through the general inventory RPC.
2. `20261204170000_create_pharmacy_stock_movement_ledger.sql` — append-only stock movements, opening-balance snapshot, movement-to-inventory facility check, and dispense/POS posting in the same transaction as their workflow state changes.
3. `20261204180000_add_facility_scoped_pharmacy_stock_card_rpc.sql` — bounded facility-scoped stock-card read surface.
4. `20261204190000_add_pharmacy_goods_receipt_posting_workflow.sql` — facility-attributed receipt creation, independent approval, atomic stock/ledger posting, rejection and worklist reads.
5. `20261204200000_add_pharmacy_stock_control_workflow.sql` — maker-checker adjustment, wastage and expiry requests.
6. `20261204210000_add_pharmacy_goods_receipt_preposting_cancellation.sql` — cancellation limited to pending, unposted receipts.
7. `20261205200000_add_pharmacy_stock_movement_reversals.sql` — maker-checker compensating reversals with source-lineage checks.
8. `20261205210000_add_pharmacy_goods_receipt_supplier_evidence.sql` — private supplier-evidence Storage bucket, receipt-bound metadata, server-side object metadata verification and short-lived secure access.
9. `20261205220000_add_pharmacy_stock_card_reversal_links.sql` — stock-card reversal linkage.
10. `20261207100000_allow_owner_cleanup_of_unregistered_pharmacy_evidence.sql` — uploader cleanup only for their own unregistered evidence object.

Corresponding source/pgTAP contracts and Pharmacy UI integration are present in the branch. These contracts have not been executed against a clean database in this checkpoint. The hosted database still has none of the new ledger, stock-control, reversal, supplier-evidence, Goods Receipt RPC or stock-card objects.

The next gate is an ordered clean PostgreSQL 17 replay followed by all pharmacy database contracts, with special attention to concurrent approval, duplicate posting, concurrent dispensing, reversal-of-reversal prevention, evidence upload/registration failure cleanup, facility isolation, and aggregate-stock-to-ledger reconciliation. Do not treat source-contract presence as proof of transaction safety. Do not deploy a trigger or ACL revocation in isolation from the complete caller migration.

Legacy inventory rows with NULL facility attribution must remain unresolved until evidence-backed ownership reconciliation. Do not infer a facility or backfill from the selected workspace, supplier, or actor.

## 4. Insurer remittance and settlement remain evidence-gated

The hosted schema still has no insurer remittance batch, remittance line, claim settlement allocation, bank-credit verification, or accounting-journal model. The existing `payments` relation is patient/invoice oriented and is not a valid insurer remittance source.

The branch's existing claim-paid guard candidate is intentionally fail-closed until a verified settlement ledger exists. Before designing that ledger, obtain the payer remittance/ERA/EOB format, facility currency policy, bank-credit evidence requirements, accounting journal interface, maker-checker rules, partial allocation/denial/recoupment semantics, and reversal treatment. Do not invent currency values, account codes, payer evidence, or journal postings.

## 5. Test-facility helper drift

The 2026-12-05 and 2026-12-07 read-only reviews document that the hosted facility helpers still evaluate system-superuser or membership paths in ways that can bypass the intended TEST-0001 restriction. The branch candidate `20261203150000_enforce_test_user_facility_helper_boundaries.sql` addresses the helper definitions and selected clinician result RPCs, but is not deployed.

The required post-deployment regression must use controlled authenticated identities, including test identities with non-TEST-0001 active-facility selections, non-TEST-0001 memberships, and elevated roles. Verify `current_user_facility_id()`, `has_facility_access(...)`, active-facility switching and patient-read data scope. Do not attempt this against production without explicit authorization and a controlled test plan.

## 6. CI evidence and remaining blockers

For commit `35a704f69e461c18937bcc22b57b81874c6e5d8c`, GitHub Actions run `47844608152` (`Quality`, push event) completed successfully. Its job steps report successful dependency audit artifact capture, typecheck, lint, operational/source contracts, dependency-security contract and production build. The Vercel status for that commit is also successful.

No pull-request-event workflow run was returned for that same commit. This Quality run is not evidence of a clean Supabase migration replay or execution of the staged pgTAP database contracts. PR #444 remains open and unmerged; GitHub currently reports it as not mergeable. No merge was attempted.

The dependency audit artifact reports unresolved advisories, including high-severity major-version upgrade paths for Vite, React Router and Zod, plus moderate transitive dependency findings. Keep the audit visible; remediate in separate compatibility groups with lockfile reproducibility, typecheck, lint, route/import regressions and build verification. Do not use blind force upgrades or suppress findings.

## 7. Ordered next actions

1. Resolve historical migration provenance and duplicate-version blockers without rewriting hosted history or fabricating a canonical baseline.
2. Re-run complete migration identity preflight and achieve clean PostgreSQL 17/Supabase replay in a disposable environment.
3. Execute all candidate pgTAP contracts and source contracts on the same exact commit; distinguish static checks from database execution.
4. Validate and then deploy, only with explicit authorization, the TEST-0001 helper correction and facility-scoped insurance reconciliation RPC.
5. Validate the full pharmacy stock/Goods Receipt/evidence/reversal vertical slice under concurrency and facility-isolation tests before any deployment.
6. Specify payer evidence, currency and accounting integration before building insurer settlement posting.
7. Remediate dependency advisories in separately tested compatibility groups.
8. Re-run live catalog/security-advisor checks after any authorized deployment and compare against this read-only baseline.

**Gate:** production migration deployment remains blocked. This checkpoint does not authorize migration apply, ledger repair, Auth/Storage changes, or merge.

## 8. Clinical workflow readiness algorithm tranche (2026-12-07)

The governance branch did not yet include the clinical workflow-readiness evaluator present on the main branch. A validated, pure evaluator has now been added to `src/lib/himsWorkflow.ts` and is explicitly limited to readiness reporting.

- Supports configurable encounter, treatment, review, medication, documentation, disposition, follow-up and specialty steps.
- Requires all required steps and their transitive prerequisites to be complete before reporting an open record as ready to sign.
- Allows unrelated optional work to remain incomplete; optional prerequisites still block dependent required work until completed or marked not applicable.
- Rejects unknown dependencies, duplicate step IDs, duplicate dependency edges, malformed IDs, unsupported domains/statuses, and dependency cycles.
- Reports sign/close readiness and read-only state; does not sign, close, persist, prescribe, administer, diagnose, or authorize any clinical action.
- Added 36 focused assertions in `scripts/clinical-workflow-readiness-contract.mjs`, registered in the aggregate npm test and the Quality workflow.
- Documented the boundary in `docs/SPECIALIST_CLINICAL_WORKFLOWS.md`.

Verification on commit `fc9a02e7017e143556e7093f83a50c6ae6268016`:
- Clinical workflow readiness contract: passed in GitHub Actions.
- All 15 forward-only insurance/pharmacy source contracts: passed in the same Quality run.
- Typecheck, lint, remaining Quality steps and production build: passed.
- Vercel status: success.
- No PostgreSQL migration replay or pgTAP database contract execution is implied by this run.
- No hosted database changes or migration deployments were made.

Persistence of workflow steps, facility-aware server-side sign/close enforcement, specialty-specific configuration and end-to-end UI integration remain unimplemented and must be developed against the existing clinical lifecycle RPC and authorization model.

## 8. Encounter submission and clinical workflow readiness — hosted verification

A separate read-only catalog inspection of the hosted `public.submit_encounter_workflow(uuid,text,timestamptz,text)` confirmed that the deployed SECURITY DEFINER function has an empty pinned search path and currently:

- Requires an authenticated caller, locks the encounter row, runs encounter facility attribution, re-reads the encounter, and asserts patient facility context.
- Rejects unresolved or mismatched encounter/patient facility attribution.
- Restricts submission to the encounter creator or the explicitly recognized elevated roles.
- Enforces the existing facility configuration flag for a principal diagnosis.
- Requires a non-empty treatment plan when prescriptions exist.
- Creates a versioned document snapshot, materializes patient billable items, locks/completes the encounter, and writes a system audit event.

The hosted function does **not** yet consume the new multi-step `evaluateClinicalWorkflowReadiness` model, and no persisted facility/specialty workflow-step configuration was established by this inspection. The current server-side principal-diagnosis and prescription/treatment-plan checks must therefore remain authoritative; the client evaluator must not be represented as a sign-off control.

### Next safe implementation sequence

1. Recover and reconcile the canonical migration baseline and duplicate historical identities; this remains the release blocker.
2. Define an evidence-backed, facility-scoped workflow configuration model with explicit versioning, ownership, allowed step domains/statuses, and audit semantics. Reuse the existing facility configuration and encounter lifecycle patterns only after schema and authorization review; do not add a second ungoverned configuration source.
3. Map actual persisted clinical facts to workflow steps using authoritative server reads. Missing, ambiguous, cross-facility, or stale evidence must remain incomplete; do not infer completion from UI state or order creation alone.
4. Extend the existing submission RPC transactionally so the server re-evaluates the active configuration and all required prerequisites under the encounter row lock before finalization. Preserve existing facility, creator/role, diagnosis, prescription, billable-item, document-version and audit boundaries.
5. Add clean PostgreSQL 17 replay, pgTAP authorization/lineage/concurrency tests, UI contract tests and browser tests before deployment.

No schema, function, row, ACL, Auth setting, Storage object, or migration-ledger change was made during this verification. No migration was deployed.
