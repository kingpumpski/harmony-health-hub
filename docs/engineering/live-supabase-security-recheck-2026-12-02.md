# Live Supabase security recheck — 2026-12-02

## Scope and safety

- Project: `harmony-health-hub`
- Project reference: `ygqoptvezotdqhtimdkr`
- Status at inspection: `ACTIVE_HEALTHY`
- PostgreSQL: `17.6.1.166`
- Observation window: 2026-12-02 13:10–13:11 UTC
- Method: read-only project metadata, migration-ledger, catalog SQL, and Supabase security-advisor queries.

No DDL, DML, migration apply, migration repair, Auth configuration change, or production data change was performed.

## Migration ledger

The linked project currently reports 417 migration rows and 417 unique versions. The earliest entry is `20260916002251 canonical_remote_schema`; the latest is `20261026141054 reconcile_lab_catalogue_sample_quantity_rpc`.

The forward-only candidate migrations dated 2026-11-27 through 2026-12-02 are not recorded in this hosted ledger. They remain staged candidates and must not be described as deployed.

## Confirmed live findings

A read-only catalog query returned:

| Check | Live result |
|---|---:|
| `lab_test_groups` / `lab_test_group_items` policies | 0 |
| Client table-grant rows to `anon` / `authenticated` on those tables | 28 |
| `public.ensure_updated_at()` function-level configuration | none |
| SECURITY DEFINER functions with no function-level configuration | 0 |

The zero-policy state is consistent with the intended RPC-only access design only if direct table privileges are also absent. The 28 client grant rows therefore remain a real exposure to close; the advisor independently reports both laboratory tables as RLS-enabled with no policies.

The function-level configuration result confirms that the staged empty-search-path correction for `public.ensure_updated_at()` has not reached the hosted database.

## Security advisor snapshot

Observed at 2026-12-02 13:10:46 UTC:

| Advisor finding | Severity | Count | Disposition |
|---|---|---:|---|
| RLS enabled, no policy | INFO | 2 | Review against the intended RPC-only panel access model; do not add broad policies. |
| Function search path mutable | WARN | 1 | Targeted correction is staged in the forward-only migration below. |
| Authenticated SECURITY DEFINER callable | WARN | 279 | Review function-by-function for auth, role, facility, ownership, search_path and caller requirements. Do not blanket-revoke EXECUTE. |
| Leaked password protection disabled | WARN | 1 | Supabase Auth configuration action; not a SQL migration. Enable only through an authorized Auth settings change and verify the resulting setting. |

The 279 authenticated SECURITY DEFINER findings are an advisor inventory, not proof that all 279 functions are exploitable. Many are intentional application RPCs. Existing source and catalog contracts must be used to distinguish expected RPC access from unintended exposure.

## Existing forward-only candidates and contracts

The current draft governance branch already stages the following relevant corrections:

- `20261127100100_harden_laboratory_panel_table_privileges_and_timestamp_trigger.sql`: revokes direct client privileges on the two laboratory panel tables and pins `ensure_updated_at()` to an empty search path.
- `supabase/tests/database/laboratory_panel_access_contract.sql` and `laboratory_panel_access_model_contract.sql`: assert no direct client table grants, RLS retention, and authenticated-only RPC access.
- `supabase/tests/database/ensure_updated_at_search_path_contract.sql`: asserts the fixed empty search path.
- `20261202100000_minimize_clinical_change_audit_payloads.sql`: replaces full clinical row snapshots in audit payloads with changed-field names and preserves the six trigger attachments.
- `20261202110000_restore_service_order_rpc_only_write_boundary.sql`: removes the legacy direct UPDATE policy and authenticated table UPDATE grant while retaining lifecycle RPCs.
- `20261202120000_harden_reports_center_submission_rpc.sql`: pins the submission RPC search path, removes PUBLIC/anon execution and restores authenticated execution.

Each candidate has a corresponding database contract in `supabase/tests/database/`. These are source and replay candidates only until the migration identity gate clears and clean disposable-database replay succeeds.

## Required next actions

1. Recover and verify the historical migration sources and resolve all 21 repository duplicate-version groups without renaming or deleting historical SQL speculatively.
2. Run the complete migration identity preflight, then clean PostgreSQL 17/Supabase replay and all database contracts on a disposable environment.
3. Review the 279 SECURITY DEFINER findings by function and caller, retaining legitimate role/facility-scoped RPCs.
4. Apply the targeted laboratory privilege and trigger search-path correction only through the approved forward-only deployment process after replay and review.
5. Enable Supabase Auth leaked-password protection through the authorized Auth configuration path, then record verification.
6. Re-run security and performance advisors and compare against this dated snapshot.

## Gate

Migration reconciliation remains **blocked**. The production ledger is unchanged. This report is evidence of the live state at the observation time, not approval to deploy the staged migrations or to alter production configuration.

## SECURITY DEFINER catalog clarification — 2026-12-02 13:12 UTC

A follow-up read-only catalog query separated function search-path configuration from the advisor's authenticated-execution warning:

| Catalog measure | Live result |
|---|---:|
| Public SECURITY DEFINER functions | 313 |
| Distinct function names (overloads included) | 310 |
| Executable by authenticated | 279 |
| Executable by anon | 0 |
| SECURITY DEFINER functions with no function-level configuration | 0 |

All 313 SECURITY DEFINER functions have an explicit function-level search_path setting. Configuration distribution:

| Function search_path | Functions | Authenticated executable |
|---|---:|---:|
| Empty search_path (`search_path=""`) | 208 | 195 |
| `pg_catalog, public` (unquoted setting) | 89 | 69 |
| Quoted `pg_catalog, public` setting | 16 | 15 |

Therefore the advisor's 279 warning count is specifically an authenticated EXECUTE exposure inventory, **not** 279 functions with mutable search_path. None of the 313 SECURITY DEFINER functions is executable by anon according to the role privilege checks. The separate mutable-search-path warning remains the single non-SECURITY-DEFINER trigger function `public.ensure_updated_at()`.

This does not establish that the 279 authenticated RPC grants are all safe: each function still needs review of its body, caller authorization, facility/tenant boundary, object ownership checks, and intended application caller. Do not revoke these grants in bulk. The 89 + 16 functions using `pg_catalog, public` are explicitly configured but should be reviewed for object qualification and shadowing risk; this is not equivalent to an unset search_path.

## Authenticated RPC authorization triage — read-only lexical screen

A further catalog screen inspected the stored definitions of the 279 authenticated-executable SECURITY DEFINER functions. This is a prioritization aid only; token presence is not proof that a predicate is correct, and absence of a literal token is not proof of missing authorization.

| Definition text indicator | Count out of 279 |
|---|---:|
| References `auth.uid()` | 275 |
| References facility context terms (`facility_id`, `active_facility`, `current_facility`) | 172 |
| References named authorization helpers (`is_admin`, `has_role`, `has_permission`, `has_facility_access`, `can_access`) | 248 |
| References `current_setting()` | 2 |
| Contains `RAISE EXCEPTION` | 267 |
| Contains both `auth.uid()` and facility-context terms | 169 |

Four authenticated-executable functions do not contain the literal `auth.uid()` token:

- `create_lab_test_catalogue_item_with_sample_quantity(...)` delegates creation to the parameterized catalogue RPC, then updates sample quantity and records an audit event.
- `create_ward_unit(...)` delegates to the overload that supplies `public.current_user_facility_id()`.
- `list_unresolved_remaining_clinical_facility_records(...)` has explicit admin/IT-admin role checks.
- `reconcile_remaining_clinical_facility_record(...)` has explicit admin/IT-admin role checks, requires an evidence reason, validates the active target facility, and locks the target row.

These four are not automatically defects, but their delegated authorization and facility semantics should be verified against the callee definitions and role helpers. The remaining 275 also require semantic review: the presence of `auth.uid()`, facility terms, or exception handling does not establish that every query is correctly tenant-scoped or that authorization occurs before mutation.

## Migration collision gate clarification

The current reviewed collision disposition manifest covers all 21 duplicate timestamp groups: 18 are marked `ordered_partial_order_review`, one `ordered_acl_review`, and two remain explicitly blocked (`20260912024500` schema/RLS conflict and `20260912162000` historical identity/divergent schema conflict). “Ordered partial review” is not proof of hosted identity or successful replay; all 21 remain part of the migration preflight failure until the complete source/identity/replay criteria are met.

The 2026-11-27 source reconciliation snapshot records 666 repository migration files against 417 hosted ledger entries: 68 exact version/name source identities, 10 version-present/name-mismatch cases, and 339 hosted versions absent from the repository. Of the 339 absent versions, 182 have same-name files at different timestamps and 157 have no same-name candidate. These are filename-level candidates only; exact SQL body equivalence and execution provenance are not established by those counts.


## Targeted SECURITY DEFINER authorization follow-up — read-only, 2026-12-02

The four authenticated-executable SECURITY DEFINER functions without a literal `auth.uid()` token were inspected against their live callees/helpers and effective function ACLs.

| Entry point | Authorization chain observed | ACL / search path | Disposition |
|---|---|---|---|
| `create_lab_test_catalogue_item_with_sample_quantity(...)` | Delegates to `create_lab_test_catalogue_item_with_parameters(...)`, which requires a non-null `auth.uid()` and `current_user_has_catalogue_create_permission('create_items' or 'create_services')`; the wrapper then updates only the returned catalogue row by its generated ID and records an audit event. | Authenticated + service_role; empty search_path. The delegate is also authenticated + service_role with empty search_path. | No immediate grant change indicated. Confirm catalogue permissions are the intended global catalogue authority; the table appears to be shared catalogue data rather than patient-tenant data. |
| Four-argument `create_ward_unit(...)` | Delegates to the five-argument overload using `current_user_facility_id()`. The five-argument overload requires an authenticated user, admin/IT-admin role, active facility and `has_facility_access(uid, facility_id)`. | Authenticated + service_role; empty search_path. The five-argument overload is authenticated + service_role and has explicit `pg_catalog, public` search_path. | Delegated facility authorization is present. Preserve the overload; include the five-argument function and helper semantics in the broader review of explicitly configured `pg_catalog, public` functions. |
| `list_unresolved_remaining_clinical_facility_records(...)` | Checks `current_user_has_role('admin') OR current_user_has_role('it_admin')` before returning a bounded list of unresolved facility records. The helper resolves the current session identity via `auth.uid()` and `has_role`. | Authenticated + service_role; empty search_path. | Role gate is present. Confirm global admin/IT-admin access is intended for this cross-facility reconciliation queue; no broadening of access recommended. |
| `reconcile_remaining_clinical_facility_record(...)` | Same current-user admin/IT-admin role gate; requires a non-trivial evidence reason, validates active target facility, locks the target row, rejects already-attributed rows, checks patient/target facility consistency where a patient exists, updates only supported entity types and records an audit event. | Authenticated + service_role; empty search_path. | Strong fail-closed controls observed. Remaining policy question is whether global admin/IT-admin roles are intentionally authorized to reconcile across facilities. |

Observed effective ACLs for these four entry points grant EXECUTE to `authenticated` and `service_role`, not `anon` or PUBLIC. The delegated catalogue creation RPC, ward overload, role helper and audit helper were also inspected. `has_role` is not directly executable by authenticated, but is invoked inside owner-executed SECURITY DEFINER helpers; this is consistent with the observed helper chain and is not a reason to grant it directly.

This is a source/catalog authorization-chain review, not an end-to-end caller test. It does not prove UI caller correctness, role assignment governance, facility isolation across all rows, or behavior under disposable clean/upgrade replay. No database mutation or grant change was made.

## CI evidence check — 2026-12-02

For commit `835d83b5e41b5d01e65e7a87f62c2828daaf4c29`, the GitHub commit-workflow lookup returned no pull-request workflow runs. The combined commit status exposed a successful Vercel deployment status only. This is not evidence that database migration contracts, TypeScript, lint, or production-build checks passed for this commit. Re-run or obtain the required CI checks before treating PR #444 as review-ready.

## Remaining targeted decisions

1. Obtain product/security-owner confirmation that admin and IT-admin roles are global for the legacy clinical facility reconciliation workflow.
2. Verify catalogue create permissions are deliberately global for the shared laboratory catalogue.
3. Continue the remaining 275-function semantic review by risk-ranked groups, checking authorization order, tenant predicates, caller expectations, helper ACLs and object ownership—not token counts alone.
4. Recover exact historical migration source and hosted execution evidence for the two blocked duplicate-version groups; no renumbering or fabricated baseline is authorized by this review.


## Follow-up: facility-context checks on selected clinical RPCs — read-only, 2026-12-02

A second risk-ranked pass examined SECURITY DEFINER write functions that did not contain a direct facility marker. Absence of a literal marker is not itself a defect: several paths are protected by delegated helpers or row triggers. The following live definitions and trigger behavior were checked in detail.

### Confirmed protection through existing helper/trigger chains

- `create_discharge_insurance_claim(...)` delegates claim creation to `create_insurance_claim_draft(...)`, which calls `assert_patient_facility_context(_patient_id)` and verifies the invoice belongs to the same patient facility. The outer function performs billing reconciliation before that call, but a failed claim-draft call aborts the transaction; no persistent side effect from that failed transaction was established in this read-only review.
- `transition_fertility_cycle_workflow(...)` has a BEFORE INSERT OR UPDATE trigger `enforce_extended_facility_lineage()`. That trigger checks patient facility lineage and rejects a mismatch when an active facility is present. It does not reject a missing active facility for a non-admin caller, so this is not equivalent to the stricter `assert_patient_facility_context` contract.
- `schedule_video_session(...)` has a BEFORE INSERT OR UPDATE trigger `enforce_remaining_facility_lineage()`, which derives facility from appointment/service order/patient and rejects an active-facility mismatch when an active facility exists. It likewise does not itself reject a null active facility.
- `create_ai_report_request(...)` has a BEFORE INSERT OR UPDATE trigger `enforce_extended_facility_lineage()`, which derives facility from the patient and checks mismatch when an active facility exists. The RPC permits multiple clinical staff roles without explicitly asserting their active facility; patient-owned self-service requests are also supported and should not be broken by a staff-only hardening change.
- `set_patient_insurance_company(...)` and `update_encounter_draft_workflow(...)` explicitly call `assert_patient_facility_context`; these are examples of the stronger caller-context contract.

### High-priority candidate: imaging completion

The live `complete_imaging_order(uuid,text,text)` SECURITY DEFINER RPC authorizes admin/radiologist roles, locks the imaging order, validates lifecycle and linked service-order state, then updates the imaging order and linked service-order/queue status. Its current body does not call `assert_patient_facility_context(o.patient_id)`.

The imaging table's `trg_enforce_imaging_facility_lineage` fires only on INSERT or UPDATE OF `patient_id, facility_id`; `imaging_orders_sync_facility` fires only on INSERT or UPDATE OF `facility_id`. The completion RPC updates report/status fields, so neither trigger supplies a caller active-facility assertion for this status transition. The current service-order triggers likewise do not establish the caller's active facility for this completion path. This is a concrete gap against the intended facility-bound imaging lifecycle and requires a forward-only correction after source/replay review.

### Recommended forward-only hardening scope

1. Add `assert_patient_facility_context(o.patient_id)` to imaging completion after the order is loaded and before linked workflow mutations.
2. Add explicit patient facility assertion for staff-initiated AI report requests while preserving the separately authorized patient-self request path.
3. Require facility context in video-session scheduling and fertility-cycle transitions for non-global clinical roles; preserve the explicit test-facility isolation and documented global admin/IT-admin behavior.
4. Add source contracts and pgTAP tests for missing active facility, mismatched active facility, matching facility, global administrator behavior, and test-user isolation.
5. Verify all corresponding UI callers set active facility before enabling these actions.

These are **candidate source repairs**, not deployed changes. Do not apply them directly to production. The 63-function lexical subset also includes global catalogue/configuration, import administration, notification/device ownership and helper-mediated clinical workflows; it must not be blanket-hardened with one generic facility predicate.


## Forward-only source repair candidate: imaging completion facility context — 2026-12-02

Added two source files to the governance branch:

- `supabase/migrations/20261202130000_enforce_imaging_completion_patient_facility_context.sql`
- `supabase/tests/database/imaging_completion_facility_context_contract.sql`

The migration preserves the existing `complete_imaging_order(uuid,text,text)` contract, role gate, lifecycle validation, linked service-order/queue updates, result notification, SECURITY DEFINER mode and empty search_path. It adds `public.assert_patient_facility_context(o.patient_id)` immediately after locking/finding the imaging order and before any lifecycle write. This reuses the existing helper, including its test-user facility isolation and admin/IT-admin behavior, rather than duplicating facility policy inside the RPC.

The migration explicitly restores the observed live ACL intent: EXECUTE for `authenticated` and `service_role`, none for `anon` or PUBLIC. The pgTAP contract checks the signature, assertion-before-write ordering, SECURITY DEFINER/search_path settings and effective execution grants.

**Verification state: SOURCE CANDIDATE ONLY.** The migration and pgTAP contract have been committed to the branch, but have not been applied to any database and have not yet been executed against a disposable PostgreSQL/Supabase instance. The contract is not considered passed until the database test runner executes it. No production changes were made.

Next in the same risk-ranked group: preserve patient-self AI report requests while requiring staff active-facility context; then harden video-session and fertility workflow transitions for non-global clinical roles. Each change needs caller review and a separate regression contract before it is considered ready.


## Forward-only source repair candidate: selected clinical RPC facility context — 2026-12-02

Added the following source files to the governance branch:

- `supabase/migrations/20261202140000_enforce_selected_clinical_rpc_patient_facility_context.sql`
- `supabase/tests/database/selected_clinical_rpc_patient_facility_context_contract.sql`

The migration makes three narrow changes after inspecting the live function bodies, ACLs, trigger behavior and application callers:

1. **AI report requests:** retains the patient portal ownership branch (including the legacy email-matched patient profile case) and all existing authorized staff roles. Staff callers, including a caller who is also a patient account owner, must now pass `public.assert_patient_facility_context(_patient_id)` before the request row is inserted. Patient-only self-service continues to use the existing ownership check without being forced into a staff facility context.
2. **Video-session scheduling:** retains the existing admin/practitioner role gate, patient-existence check, time validation, room naming, payment defaults and return contract. It now asserts patient facility context before inserting a session.
3. **Fertility-cycle transitions:** retains the existing admin/practitioner/nurse/midwife role gate, status vocabulary, outcome handling, audit event and return type. It locks and resolves the cycle's patient first, asserts facility context, and only then updates the cycle.

The three functions retain their SECURITY DEFINER mode and existing `pg_catalog, public` function search_path. Their observed effective authenticated/service-role execution grants are explicitly restored; PUBLIC and anon remain excluded. The shared helper remains the single source of truth for active-facility enforcement, TEST-0001 isolation and admin/IT-admin exceptions.

The application caller review confirmed that the Patient Portal calls `create_ai_report_request` for its self-service flow and the staff Telemedicine page calls `schedule_video_session`. The database remains the authoritative enforcement boundary; client-side facility selection is not treated as a security control.

**Verification state: SOURCE CANDIDATE ONLY.** Both files were committed to the governance branch. The pgTAP contract has not yet been executed, and the migration has not been applied to any database. Clean PostgreSQL 17/Supabase replay, the complete database contract suite, UI integration checks and migration identity reconciliation remain required. No production database changes were made.


## Sensitive clinical table direct-privilege correction — 2026-12-02

A fresh read-only catalog inspection found that `ai_report_requests`, `fertility_cycles`, and `video_sessions` all have RLS enabled, but their direct ACLs still included unnecessary client privileges. In particular, `anon` had SELECT plus non-DML table privileges on `ai_report_requests`, and broad table privileges (including INSERT/UPDATE/DELETE/TRUNCATE) on `fertility_cycles` and `video_sessions`. No anonymous policies were present on these tables. Authenticated had SELECT plus unnecessary non-DML privileges.

Added the following source candidate and regression contract:

- `supabase/migrations/20261202150000_restrict_sensitive_clinical_table_client_privileges.sql`
- `supabase/tests/database/sensitive_clinical_table_privilege_contract.sql`

The migration revokes all direct table privileges from PUBLIC, anon and authenticated, then restores authenticated SELECT only. RLS policies are not modified; service_role grants are not modified. The contract checks RLS retention, authenticated read-only access, removal of anon privileges, retention of table policies, service-role workflow access, and absence of PUBLIC ACL entries.

This is a narrow table-level correction. It does not replace row-level authorization, and it does not remove authenticated SELECT used by the existing portal/workspace reads.

**Verification state: SOURCE CANDIDATE ONLY.** Catalog findings were read-only. The migration has not been applied and the pgTAP contract has not been executed. PostgreSQL 17/Supabase clean replay and full migration identity preflight remain blocked by the historical migration inventory. No production database changes were made.


## Expanded anonymous table-privilege inventory — 2026-12-02

A second read-only catalog sweep across all 156 public tables found RLS enabled on all 156, but 111 tables still confer at least one effective table privilege to `anon`. The current catalog reports anonymous DML privileges on 93 tables, and TRUNCATE/MAINTAIN privileges on 111 tables. In the policy cross-check, 109 of the 111 tables with effective anonymous privileges have no policy targeted to anon or PUBLIC. RLS blocks ordinary row access when no applicable policy exists, but TRUNCATE and other non-DML privileges are not made safe by row policies.

This is a high-priority least-privilege backlog, not evidence that all 109 tables are currently readable or writable by anonymous callers. No global revoke was staged: each table's direct UI/API use, public-facing exception, service-role workflow and existing grants must be checked before selecting the exact correction set. The new sensitive clinical-table migration above is intentionally limited to three tables whose caller requirements and authenticated read-only contract were reviewed. The next tranche should prioritize high-sensitivity clinical, identity, financial, audit and workflow tables, then add a table-by-table privilege contract before applying any broader correction.

No live privileges were changed by this inventory.


## Targeted operational audit ACL follow-up — read-only review and forward-only candidate — 2026-12-02

A focused catalog and caller review examined the operational audit table, separate from the patient-audit tables already covered by the 2026-11-27 candidate migration.

### Live catalog evidence

- `public.audit_logs` has RLS enabled and one policy: `admins_read_audit_logs`, a SELECT-only policy for `authenticated` that checks the current user's admin role.
- The hosted effective privileges nevertheless include broad `anon` table privileges (including SELECT, DML, TRUNCATE and MAINTAIN) and authenticated non-DML privileges beyond the SELECT surface.
- The table's only inspected application-side use is via its database audit trigger; no direct frontend `.from('audit_logs')` call was found in the repository search.
- The trigger `audit_operational_row_change` is SECURITY DEFINER with `search_path=pg_catalog, public`. This candidate does not alter that function or trigger.
- The separate `patient_audit_log` already has a forward-only source candidate that revokes direct client table grants and restores authenticated SELECT, and its Patient Audit page reads only the audit event metadata fields. The hosted database still shows its older policy/grant state because the candidate has not been deployed. This follow-up does not duplicate or rewrite that earlier candidate.

### New source candidate

Added:

- `supabase/migrations/20261202160000_restrict_operational_audit_table_client_privileges.sql`
- `supabase/tests/database/operational_audit_table_privilege_contract.sql`

The migration revokes direct table privileges on `public.audit_logs` from PUBLIC, anon and authenticated, then restores authenticated SELECT only. It leaves RLS policies, the audit trigger, trigger function, ownership and service_role ACLs unchanged. The pgTAP contract checks authenticated read-only access, absence of anon and PUBLIC ACLs, RLS/policy retention and service_role workflow access.

**Verification state: SOURCE CANDIDATE ONLY.** The migration has been committed to the governance branch; it has not been applied to any database and its pgTAP contract has not been executed. No hosted ACL, policy, trigger or data changes were made.

### Next risk-ranked ACL review

Continue with read-only surfaces whose current policy set appears SELECT-only, especially billing item payment, invoice-item, payment, insurance-claim and laboratory result tables. For each, verify all repository callers and any realtime subscriptions before considering a revoke. Tables with authenticated INSERT/UPDATE/DELETE policies, patient-self service paths, or direct writes must remain out of scope until their workflow contracts are understood. No blanket revoke is approved by this review.


## Financial table privilege tranche — read-only review and forward-only candidate — 2026-12-02

A focused read-only catalog review examined billing and insurance relations with effective anonymous privileges. Six tables had authenticated SELECT-only RLS policy sets while direct table ACLs still granted anon broad privileges and authenticated unnecessary non-DML privileges (and, on `billing_tariff_adjustments`, direct DML privileges without matching authenticated DML policies):

- `invoices`
- `invoice_items`
- `payments`
- `insurance_claims`
- `billing_item_payments`
- `billing_tariff_adjustments`

The review retained the existing policy semantics. In particular, invoice reads continue to include the patient-owner self-service policy and staff/facility read policies; claims retain the existing staff/facility read policies; billing item payments and tariff adjustments retain their role-limited read policies. No policy was added, dropped or broadened.

Repository caller searches found dashboard, workspace-search and payment-notification reads of invoices, payments and insurance claims. No direct frontend table mutation call was found for the six selected tables. The notification Edge Function performs an authenticated invoice read and separately checks caller roles and invoice/patient association. This caller review is bounded by repository search and is not a runtime integration test.

Two related tables were deliberately excluded:
- `insurance_cases` has an authenticated ALL policy with role and facility constraints.
- `invoice_item_payments` has an authenticated ALL policy with an admin/accountant/front-desk role gate.

They require separate mutation-path review and are not covered by the read-only tranche.

Added source candidate and regression contract:

- `supabase/migrations/20261202170000_restrict_financial_table_client_privileges.sql`
- `supabase/tests/database/financial_table_privilege_contract.sql`

The migration revokes direct table privileges from PUBLIC, anon and authenticated on the six selected tables, then restores authenticated SELECT only. It leaves all RLS policies, triggers, table ownership and service_role ACLs unchanged. The pgTAP contract checks RLS retention, authenticated SELECT-only privileges, no anon or PUBLIC ACL, the existing SELECT-only policy model, and service_role read/write access.

**Verification state: SOURCE CANDIDATE ONLY.** The migration and test contract are committed to the governance branch but have not been applied to any database; the pgTAP contract has not been executed. No hosted privileges, policies, triggers or financial data were changed. A clean PostgreSQL 17/Supabase replay and complete migration identity gate remain mandatory before deployment consideration.

### Remaining finance review

`insurance_cases`, `invoice_item_payments`, `insurance_companies`, `insurance_service_tariffs`, `service_tariffs` and `billing_overrides` remain outside this correction. Their policy sets or write paths are broader and need individual review of UI callers, RPCs, facility scoping, and intended administrator/accountant permissions. No global financial-table revoke is approved.


## Laboratory order/result privilege tranche — read-only review and forward-only candidate — 2026-12-02

A read-only catalog and repository caller review identified two additional laboratory tables with broad effective anon privileges and authenticated SELECT-only RLS policy sets:

- `lab_orders`: existing clinical-staff, facility-scope and facility-identity SELECT policies.
- `lab_results`: existing clinical-staff and facility-identity SELECT policies.

Repository callers found for these relations are read surfaces in the practitioner dashboard and global workspace search. The search did not find direct frontend table mutation calls. Laboratory mutations remain outside this table-ACL correction and continue to require their existing workflow/RPC and service-role paths.

The following were deliberately excluded:
- `lab_result_attachments`: has a facility-scoped technician INSERT policy.
- `lab_tests`, `lab_test_catalog`, `lab_test_catalogue`, `lab_test_parameters`: have explicit role-scoped catalog or workflow write policies.
- `lab_specimens`: has an explicit deny-direct-client-access policy.
- `lab_test_groups` and `lab_test_group_items`: remain covered by the separate existing RPC-only panel-table candidate.

Added:

- `supabase/migrations/20261202180000_restrict_laboratory_order_result_client_privileges.sql`
- `supabase/tests/database/laboratory_order_result_privilege_contract.sql`

The migration revokes direct table privileges from PUBLIC, anon and authenticated on `lab_orders` and `lab_results`, then restores authenticated SELECT only. It leaves RLS policies, triggers, table ownership and service_role ACLs unchanged. The pgTAP contract checks RLS retention, authenticated SELECT-only privileges, no anon/PUBLIC ACL, preservation of the existing SELECT-only policy model, and service_role workflow access.

**Verification state: SOURCE CANDIDATE ONLY.** The migration and contract are committed to the governance branch but have not been applied to any database; the pgTAP contract has not been executed. No hosted privileges, policies, triggers or laboratory data were changed. Clean PostgreSQL 17/Supabase replay and migration identity reconciliation remain mandatory before deployment consideration.


## Medication and pharmacy read-surface tranche — read-only review and forward-only candidate — 2026-12-02

A risk-ranked catalog review found three medication-related tables with broad anonymous table privileges but existing read-oriented or non-direct-write client access:

- `medication_administrations`: RLS includes a role-gated ALL policy, but authenticated direct table ACLs currently permit SELECT and TRUNCATE rather than DML. The AI clinical-assist Edge Function has a bounded explicit-column read; no browser-side direct mutation caller was found.
- `prescriptions`: existing RLS policies are SELECT-only (clinical staff and facility/identity scope); repository callers found are dashboard reads.
- `pharmacy_inventory`: the table has facility-scoped SELECT plus pharmacist/admin UPDATE and DELETE policies, but the live authenticated table ACL does not currently grant INSERT, UPDATE or DELETE. Repository callers found include dashboard reads and an administrator bulk-import path that uses the authorized `create_pharmacy_inventory_item` RPC rather than direct service-table inserts.

Added:

- `supabase/migrations/20261202190000_restrict_medication_table_client_privileges.sql`
- `supabase/tests/database/medication_table_privilege_contract.sql`

The migration revokes direct table privileges from PUBLIC, anon and authenticated on these three relations, then restores authenticated SELECT only. It preserves all RLS policies, triggers, ownership and service_role privileges. The pgTAP contract checks RLS retention, authenticated SELECT-only ACLs, no anon/PUBLIC ACL, presence of the existing policy model, and service_role workflow access.

The following pharmacy tables were deliberately excluded because their policies explicitly support broader staff workflows: `pharmacy_dispensing_plans`, `pharmacy_pos_sales` and `pharmacy_goods_receipts`. Medication catalogue data and role-scoped lab/pharmacy reference tables also remain separate.

**Verification state: SOURCE CANDIDATE ONLY.** No migration was applied and no database contract was executed. No hosted ACL, policy, trigger or medication data was changed. The migration identity gate and clean PostgreSQL 17/Supabase replay remain blockers to deployment.


## Pharmacy workflow ACL tranche — read-only review and forward-only candidate — 2026-12-02

A follow-up catalog review separated three pharmacy workflows rather than applying a blanket revoke:

- `pharmacy_dispensing_plans`: authenticated users have read access and an ALL RLS policy for the intended staff roles, but direct authenticated table ACLs do not grant INSERT/UPDATE/DELETE. Pharmacy dispensing is performed by SECURITY DEFINER lifecycle RPCs, which write the plan and linked service order.
- `pharmacy_pos_sales`: the same observed ACL shape applies: authenticated read access, role-gated ALL policy, but no authenticated direct DML grant. The table's non-DML privileges are not needed for ordinary application workflows.
- `pharmacy_goods_receipts`: authenticated pharmacist/admin INSERT, UPDATE and DELETE grants match explicit pharmacist/admin RLS policies and the approval workflow. These authenticated writes are intentionally preserved.

All three tables had broad effective anonymous privileges despite having no anonymous policy. No anonymous application path was identified for these workflow tables.

Added:

- `supabase/migrations/20261202200000_restrict_pharmacy_workflow_client_privileges.sql`
- `supabase/tests/database/pharmacy_workflow_privilege_contract.sql`

The migration revokes all direct privileges from PUBLIC and anon on the three tables. It additionally resets authenticated privileges on dispensing plans and POS to SELECT only, while preserving the authenticated pharmacist/admin DML grants on goods receipts. It does not alter RLS policies, triggers, table ownership or service_role ACLs. The pgTAP contract checks anonymous privilege removal, authenticated table-level boundaries, RLS/policy retention and service_role workflow privileges.

**Verification state: SOURCE CANDIDATE ONLY.** The migration and test contract are committed to the governance branch but have not been applied to any database. The pgTAP contract has not been executed. No hosted ACL, policy, trigger or pharmacy data was changed. The historical migration identity gate and clean PostgreSQL 17/Supabase replay remain required before deployment consideration.


## Patient audit append-only boundary — read-only review and forward-only candidate — 2026-12-02

A targeted audit-history review found that the live `patient_audit_log` table had accumulated administrator INSERT/UPDATE/DELETE policies and authenticated table privileges, despite earlier repository migrations explicitly describing patient audit history as append-only and revoking application-level writes. The Patient Audit page only reads audit entries. Patient changes are captured by the `patients` table trigger `t_patient_audit_changes`, which invokes the SECURITY DEFINER function `audit_patient_changes()` to write the audit row.

Added:

- `supabase/migrations/20261202210000_restore_patient_audit_append_only_boundary.sql`
- `supabase/tests/database/patient_audit_append_only_contract.sql`

The migration removes the three administrator DML policies, revokes direct client privileges from PUBLIC, anon and authenticated, then restores authenticated SELECT only. It preserves the staff/admin read policy, the patient audit trigger and its SECURITY DEFINER write path, table ownership and service_role privileges. It does not alter the existing audit payload shape or historical records.

**Verification state: SOURCE CANDIDATE ONLY.** The migration and pgTAP contract are committed to the governance branch but have not been applied to any database. The contract has not been executed. No hosted ACL, policy, trigger, audit row or patient data was changed. Clean PostgreSQL 17/Supabase replay and migration identity reconciliation remain mandatory.


## Pharmacy facility-isolation follow-up — read-only findings and blocked scope — 2026-12-02

A second read-only pass examined the SECURITY DEFINER pharmacy lifecycle functions and the goods-receipt data model.

### Confirmed facility-bound lifecycle paths

- `prepare_pharmacy_dispensing(...)` requires an authenticated admin/IT-admin/pharmacist role, resolves the prescription's patient facility with `assert_patient_facility_context`, requires prescription facility attribution to match, and selects inventory only from that facility.
- `confirm_pharmacy_dispense(uuid)` repeats the patient-facility assertion and verifies plan, prescription, service-order and inventory facility linkage before changing stock and lifecycle status.
- `create_pharmacy_pos_sale(...)` requires an active facility, selects stock from that facility, asserts patient facility context for existing patients, and creates the sale and service order with the same facility.
- `confirm_pharmacy_pos_sale(uuid)` locks and confirms the sale, service order and inventory against the caller's active facility.

These functions are SECURITY DEFINER with an empty search_path in the live catalog. This is a positive, narrow confirmation; it is not a full review of every SECURITY DEFINER function in the system.

### Goods receipt facility boundary remains unresolved

The live `pharmacy_goods_receipts` relation has no `facility_id` column. Its read policy is clinical-staff-wide, while its write policies are role-only pharmacist/admin checks. The receipt references an inventory row, and inventory is facility-attributed, but the receipt policy itself does not bind access to that inventory row's facility. The application code search did not find a direct browser table caller for goods receipts; the inspected source migration describes an approval trigger that applies approved quantities to inventory.

Do not add a guessed facility column or blanket policy rewrite. The correct forward-only design must establish whether goods receipts are intended to be global supplier receipts or facility-specific stock receipts, then enforce the selected model consistently across the receipt, inventory, approval trigger, RLS, and any UI/RPC workflow. This remains a data-model/security blocker, not a completed repair.

### Patient audit payload minimization remains a separate compatibility task

The live `audit_patient_changes()` trigger writes complete OLD/NEW patient row snapshots to `patient_audit_log`. The Patient Audit UI currently selects and displays the `old_record` and `new_record` fields. The append-only ACL candidate above intentionally preserves that payload contract. Replacing it with changed-field names only requires a coordinated UI and database contract change; do not silently remove snapshot fields in a database-only migration.

No live facility policy, receipt schema, trigger, RPC or audit payload was changed by this follow-up.


## 2026-12-03 pharmacy receipt and patient-audit recheck — read-only

A further read-only catalog check of hosted project `ygqoptvezotdqhtimdkr` examined `pharmacy_goods_receipts`, `pharmacy_inventory`, and `patient_audit_log`. No SQL mutation was issued.

### Goods receipt approval trigger discrepancy

The hosted `pharmacy_goods_receipts` relation has the expected approval columns (`status`, `approved_by`, `approved_at`, `rejection_reason`) and pharmacist/admin INSERT, UPDATE and DELETE RLS policies. However, the live trigger catalog returned only the operational audit trigger for this relation. It did **not** return the source-defined `apply_goods_receipt_trg`; the corresponding `public.apply_goods_receipt()` function was also absent from the queried live function catalog.

The repository migration `20260503020500_53bc6e13-7a59-4b5a-87b9-dd5e8ac01223.sql` defines an approval-transition trigger that increments the linked inventory quantity when a receipt is approved. The hosted catalog observation therefore conflicts with that source expectation. Do not assume goods-receipt approval currently posts stock to inventory, and do not add a replacement trigger until migration identity/provenance and the intended live workflow are reconciled. This is a high-priority operational integrity blocker: approval records may not be reflected in inventory under the inspected hosted state.

The table also still lacks a `facility_id` column. The existing receipt policies are role-based rather than inventory-facility-bound, so the previously recorded facility ownership question remains open.

### Patient audit UI compatibility correction

The current governance-branch `src/pages/PatientAudit.tsx` selects only `id, action, changed_at, changed_by, changed_fields` and displays the changed-field names. It does not select or display `old_record` or `new_record`. The earlier note in this report that the current Patient Audit screen reads those snapshot fields is stale and is corrected by this observation.

The live `audit_patient_changes()` trigger still stores full OLD/NEW patient-row JSON snapshots for UPDATE events (and the relevant single snapshot for INSERT/DELETE). The UI currently avoids exposing those snapshots, but they remain stored in the audit table. Payload minimization is therefore a worthwhile privacy/data-minimization candidate, subject to a backward-compatibility review of any other consumers, exports, or administrative audit tooling. Do not remove the columns or rewrite historical audit records as part of a trigger-only change.

### Live catalog scope and limits

The three relations inspected have RLS enabled. `patient_audit_log` still has administrator INSERT/UPDATE/DELETE policies in the hosted catalog despite the append-only forward-only candidate existing in the repository branch; that candidate is not deployed. `pharmacy_goods_receipts` has the four previously observed policies (clinical-staff read and pharmacist/admin insert, update, delete). The inventory relation has facility-scoped read plus pharmacist/admin update/delete policies.

These observations establish the catalog state returned by this read-only query only. They do not prove whether an omitted trigger was intentionally removed, whether the source migration was historically applied and later superseded, or whether an alternative stock-posting path exists elsewhere. Required next steps are to inspect all receipt writers and inventory adjustment RPCs, recover exact hosted migration execution evidence, and run a disposable replay before proposing a corrective migration. Production remains unchanged.


### Historical provenance check for the missing receipt trigger

A read-only query of `supabase_migrations.schema_migrations` for versions beginning `20260503` returned no rows. This is consistent with the already documented hosted-ledger boundary (earliest hosted version `20260916002251`) and means the repository file `20260503020500_53bc6e13-7a59-4b5a-87b9-dd5e8ac01223.sql` is not evidence that this particular hosted project executed that migration. The absent trigger cannot be classified as a dropped deployed object on this evidence; it may reflect the known divergence between the historical repository migration set and the hosted reconstructed baseline.

Do not restore the trigger by copying the old migration in isolation. First recover the hosted baseline/source provenance and determine whether an equivalent receipt-posting function exists under another name or whether current application workflows intentionally use a different stock-receipt path. Until then, goods-receipt approval-to-inventory posting remains unverified and must be treated as a release blocker for stock-receipt workflows.


## 2026-12-03 receipt workflow caller and stock-path verification — read-only

The source and hosted-catalog review was extended to the complete receipt-to-stock path.

### Repository caller search

Repository-wide searches for the exact relation name `pharmacy_goods_receipts` found its schema/type declarations and migration definitions, but no application component, Edge Function, or client RPC caller that creates, approves, rejects, or lists goods receipts. The pharmacy inventory bulk-import Edge Function explicitly tells users to use a Goods Receipt to add stock to an existing drug, but its actual write path calls `create_pharmacy_inventory_item` only for new inventory records; it does not write a goods-receipt row.

The Patient Audit source on the governance branch was re-fetched and confirms the UI selects only `id, action, changed_at, changed_by, changed_fields`; it neither selects nor displays `old_record` / `new_record`. Those snapshots remain in the database, but the UI does not depend on them. The earlier compatibility statement that the UI reads snapshot fields is therefore incorrect and is superseded by this confirmation.

### Hosted stock-path search

A read-only search of public function definitions for references to `pharmacy_goods_receipts` or `pharmacy_inventory` returned no matching functions in the inspected catalog query. The relation columns confirm `pharmacy_goods_receipts.inventory_id` points to inventory and that `pharmacy_inventory` has `facility_id`; the receipt relation itself still has no facility key.

This does not prove no stock changes can ever occur: direct authenticated table writes or an external workflow could exist. It does mean the inspected hosted database did not expose a receipt-posting trigger/function or an RPC implementation referencing the receipt relation, and the repository search did not locate an application receipt workflow. Do not describe goods-receipt approval as implemented or verified.

### Engineering disposition

Treat Goods Receipt as an incomplete/unverified workflow, not merely a missing trigger repair. Before implementing it, define the intended user journey and accounting/stock invariants: receipt creation must not change available stock; approval must post exactly once; rejection/cancellation must not post; corrections must use compensating movements rather than silently rewriting posted quantities; each receipt must be attributable to the inventory facility; and concurrent approvals must not double-post. The implementation should use a facility-scoped, authenticated RPC and an immutable stock-movement ledger with a unique receipt-to-posting relationship, plus tests for duplicate/concurrent approval and cross-facility attempts.

No migration was authored for this workflow in this pass because the live schema and application callers do not establish an existing supported contract to preserve. The next safe implementation step is a design/source review against the existing inventory movement model and accounting conventions, followed by a forward-only migration candidate and pgTAP contract. No live schema, ACL, trigger, function or data was changed.


## 2026-12-03 risk-ranked patient-directory and clinical-snapshot RPC review — read-only

A focused semantic review examined three authenticated SECURITY DEFINER read RPCs and the test-mode helpers. All inspected functions have an explicit empty search_path and require authenticated execution.

### Patient directory

`get_patient_directory(text, integer)`:
- Allows the documented staff roles and rejects unauthenticated/unauthorized callers.
- Requires an active facility for non-platform roles and scopes their query to that facility.
- Returns sensitive identifiers/insurance fields only to the designated clinical, finance/front-desk and platform roles; other allowed staff receive NULL for those fields.
- Platform roles (`admin`, `it_admin`, `system_superuser`) are treated as global only when no active facility is selected; with an active facility, the query is scoped to that facility.

This is a deliberate-looking role model, but it has no explicit `hms_current_user_is_test_user()` / `hms_test_facility_id()` predicate. Since the same repository's clinical lifecycle RPCs explicitly evaluate test-user isolation before privileged-role exceptions, the patient-directory global-role exception needs a product/security-owner decision and a test-mode caller test. Do not assume the platform-role bypass is intended for test accounts.

### Patient clinical snapshot

`get_patient_hub_clinical_snapshot(uuid)`:
- Requires authentication and one of the patient, core clinical, laboratory, pharmacy, IT-admin or system-superuser roles.
- Patient users must match the patient row through `user_id` or the verified email fallback.
- Non-patient users other than admin/IT-admin/system-superuser must pass `current_user_has_facility_access(patient.facility_id)`.
- The returned sections are role-filtered: laboratory results are restricted to approved orders/results; prescriptions are included for pharmacy; other clinical sections are limited to patient/core clinical roles.
- The three platform roles bypass the facility helper, and the function does not explicitly invoke the test-user isolation helpers.

This is another candidate for a focused test-mode isolation review, especially for privileged test accounts. The observed code is not sufficient to call it a confirmed vulnerability: actual test-user role assignment, runtime configuration, intended platform-admin semantics and UI caller behavior must be established first.

### Test-mode helper semantics

`hms_current_user_is_test_user()` returns true only when the global test runtime is enabled and the authenticated user has an enabled row in `hms_test_users`. `hms_test_facility_id()` resolves the active facility whose code is `TEST-0001`.

### Disposition and required tests

No migration or function replacement was staged from this lexical review. Before hardening, verify:
1. Whether platform admins and system superusers can also be designated test users.
2. Whether test users must always be confined to TEST-0001, including when they hold privileged roles.
3. Whether platform administrators intentionally need global directory/snapshot access while test mode is active.
4. Whether UI routes call these RPCs for test users and what active-facility context is supplied.

If test users must be isolated irrespective of role, add explicit test-user checks before platform-role bypasses in the affected RPCs and test both positive TEST-0001 access and negative access to every non-test facility. Preserve the existing non-test platform-admin semantics. No hosted function, ACL, data, or configuration was changed.


## 2026-12-03 confirmed Patient Hub test-facility isolation gap — read-only

A deeper live-definition comparison resolved the previously open test-user question for `get_patient_hub_clinical_snapshot(uuid)`.

### Intended shared helper contract

The hosted `public.assert_patient_facility_read_context(uuid)` helper explicitly:
1. Requires an authenticated user and a valid, active patient record.
2. Rejects patients with unresolved facility attribution.
3. Checks `hms_current_user_is_test_user()` **before** any administrator exception.
4. Requires the dedicated active `TEST-0001` facility and rejects test users attempting to read patients outside it.
5. Allows non-test admin/IT-admin cross-facility reads.
6. Requires active-facility equality for other users.

The parallel write helper `assert_patient_facility_context(uuid)` also checks test-user isolation before admin/IT-admin bypasses.

### Snapshot RPC does not use that contract

The live `get_patient_hub_clinical_snapshot(uuid)` definition instead:
- Gives `admin`, `it_admin`, and `system_superuser` an unconditional facility-check bypass.
- Uses `current_user_has_facility_access(patient.facility_id)` only for non-patient callers outside those three privileged roles.
- Does not call either `assert_patient_facility_read_context` or `hms_current_user_is_test_user`.

Therefore a user who is both designated as a test user and assigned one of those privileged roles can reach the snapshot's role bypass without the test-facility guard. This is a **confirmed inconsistency with the shared helper's explicit test-isolation contract**, not merely a missing lexical token. It is a high-priority clinical-data isolation defect candidate. The precise exploitability still depends on whether privileged roles are assignable to test users in the current deployment, but the database helper is explicitly designed to handle that combination safely and the snapshot bypasses it.

### Additional historical/helper divergence

Repository migration `20261002071000_superadmin_patient_history_context_access.sql` intends to add `system_superuser` to `assert_patient_facility_read_context`'s privileged-role condition so the platform superuser can read within the explicitly selected facility context after the test-mode guard. The inspected hosted helper currently grants cross-facility bypass to `admin` and `it_admin` only; it does not include `system_superuser`. Meanwhile the current snapshot RPC independently grants `system_superuser` an unconditional bypass. This is another concrete mismatch between the helper's shared policy and the snapshot's bespoke policy.

### Safe forward-only correction shape

Do not alter the helper's existing semantics or weaken other patient-read RPCs. A narrow replacement of `get_patient_hub_clinical_snapshot(uuid)` should:
- Preserve its existing role gates, patient ownership matching, role-filtered JSON fields, approved-only lab results, and empty search_path.
- For patient self-service, preserve the current ownership proof and do not require a staff active-facility context.
- For every non-patient caller, call `assert_patient_facility_read_context(_patient_id)` before returning clinical content. This enforces TEST-0001 before any admin/IT-admin exception and requires a selected facility for system_superuser under the currently inspected helper.
- Add explicit regression cases for a privileged test user attempting a non-test facility, a privileged test user reading TEST-0001, system_superuser with matching/missing active facility, non-test admin/IT-admin cross-facility access, ordinary staff matching/mismatched facility, patient self-access and patient ownership mismatch.

Before creating the migration, verify the exact current function definition and helper signatures on the disposable replay target and reconcile why the hosted helper differs from the repository's 2026-10-02 migration. This correction is a source candidate only; no hosted function or ACL was changed.


## Forward-only candidate: Patient Hub clinical snapshot test isolation — 2026-12-03

Added:
- `supabase/migrations/20261203100000_enforce_patient_snapshot_test_facility_boundary.sql`
- `supabase/tests/database/patient_snapshot_test_facility_boundary_contract.sql`

The candidate preserves the Patient Hub snapshot RPC signature, SECURITY DEFINER mode, empty search_path, authenticated grant, existing role gates, patient ownership fallback, role-filtered JSON shape and approved-only laboratory result filter.

It adds a TEST-0001 check before all patient/staff role branches for every designated test user, including privileged staff and patient self-service accounts. For non-patient callers it then delegates facility authorization to the shared `assert_patient_facility_read_context(uuid)` helper before returning clinical data. This removes the snapshot's bespoke privileged-role bypass and makes staff reads follow the shared facility-read contract. Patient self-service continues to require the existing user-id/email ownership match; test patients additionally must belong to TEST-0001.

The seven-assertion pgTAP contract checks signature preservation, test helper usage/order, shared facility helper usage before return, patient ownership check retention, SECURITY DEFINER/search_path/role ACL, and approved-only laboratory filtering.

### Important remaining verification

- The contract has not been executed.
- No clean disposable replay has been run.
- The live helper and function bodies were inspected read-only, but the historical migration chain that should produce them remains unreconciled.
- The migration is a candidate only and has not been applied to the hosted project.
- Before release, add behavior-level tests with controlled test identities for TEST-0001 success, non-test-facility rejection, privileged-role test account rejection, system_superuser selected-facility requirement, non-test admin/IT-admin cross-facility behavior, and patient ownership success/failure.


## 2026-12-03 patient-directory test-facility isolation — forward-only candidate

A read-only inspection of the live `get_patient_directory(text, integer)` definition found that it supports platform administrator, IT administrator and system-superuser global directory access whenever no active facility is selected. Unlike the shared patient read/write context helpers, it does not evaluate the test-user helpers before that platform-role behavior.

The existing function correctly requires an active facility for non-platform staff, scopes their rows to that facility, and masks Ghana Card and insurance/membership fields for roles that are not allowed to see them. Those existing role gates and field filters are retained.

Added:
- `supabase/migrations/20261203110000_enforce_patient_directory_test_facility_boundary.sql`
- `supabase/tests/database/patient_directory_test_facility_boundary_contract.sql`
- Extended `scripts/runtime-patient-directory-pharmacy-pages-contract.mjs` with source assertions for the new migration. The existing `test:runtime-patient-directory` package script already invokes this contract.

For designated test users, the replacement resolves `hms_test_facility_id()` and assigns that facility to the query context before platform-role handling. A missing TEST-0001 facility fails closed. As a result, even a test user holding a platform role is scoped to TEST-0001, while non-test platform administrators retain the existing global-directory behavior when no facility is selected. The existing sensitive-field role filtering and authenticated-only RPC grant are preserved.

The six-assertion pgTAP contract checks the signature, helper usage, ordering before platform-role logic, TEST-0001 query scoping, sensitive-field filtering, SECURITY DEFINER/search_path and authenticated-only execution.

### Verification and release limits

- The live function definition and role logic were inspected read-only.
- Migration, pgTAP contract and static source-contract updates are committed to the governance branch.
- Neither the static contract nor pgTAP test has yet been executed on the latest head.
- No live function, ACL, schema, data or test-mode configuration was changed.
- No clean disposable replay has run; the historical migration identity blockers remain unresolved.
- Add behavior-level tests using controlled identities for a privileged test account, TEST-0001 scoping, missing TEST-0001 configuration, ordinary staff facility scoping, and non-test platform global access before release.


## 2026-12-03 insurance RPC and client-privilege review — read-only

A targeted read-only inspection reviewed insurance claims, cases, insurer master data and tariffs in the hosted project.

### Live table ACL findings

All four relations have RLS enabled. The live ACL catalog nevertheless contains explicit direct grants to `anon` on all four relations, including SELECT, INSERT, UPDATE, DELETE, TRUNCATE, TRIGGER, REFERENCES and PostgreSQL 17 MAINTAIN. No insurance-table RLS policy is targeted to `anon`; the observed policies target authenticated users. RLS does not protect TRUNCATE or MAINTAIN, so the direct anonymous structural privileges must be removed even though ordinary row access is policy-filtered.

The authenticated access model differs by relation:
- `insurance_cases` and `insurance_claims`: authenticated SELECT is the intended direct table path; mutations are implemented through authenticated SECURITY DEFINER lifecycle RPCs.
- `insurance_companies` and `insurance_service_tariffs`: authenticated CRUD is part of the existing administrator/accountant master-data contract and is constrained by their authenticated RLS policies. Preserve those DML grants, but remove TRUNCATE, MAINTAIN, TRIGGER and REFERENCES.

### Forward-only privilege candidate added

Added:
- `supabase/migrations/20261203120000_restrict_insurance_table_client_privileges.sql`
- `supabase/tests/database/insurance_table_privileges_contract.sql`

The migration revokes all direct client privileges on the four insurance relations from PUBLIC, anon and authenticated, then restores only the intended authenticated privileges:
- SELECT on insurance cases and claims.
- SELECT/INSERT/UPDATE/DELETE on insurer master data and tariffs.

The 19-assertion pgTAP contract checks the absence of anonymous ACL entries and effective privileges (including inherited PUBLIC grants), read-only claims/cases access, removal of authenticated TRUNCATE/MAINTAIN/TRIGGER/REFERENCES, and preservation of the master-data CRUD contract. It is a source candidate only; the test has not been executed and no hosted ACL was changed.

### Insurance RPC authorization findings

The following write paths use the shared patient facility-context helper:
- `create_insurance_claim_draft(...)`
- `transition_insurance_claim_canonical(...)`
- `update_insurance_case(...)`
- `update_insurance_claim_financials(...)`

`create_discharge_insurance_claim(...)` delegates to `create_insurance_claim_draft(...)`; the inner helper validates patient and invoice facility before inserting the claim, and a failed inner call aborts the transaction.

A separate write RPC, `activate_patient_visit_coverage(uuid,text,uuid,date)`, performs its own facility comparison and lets admin/IT-admin bypass that comparison. It does not call `assert_patient_facility_context` or explicitly check the test-user helpers. This is inconsistent with the shared test-mode isolation ordering used by other patient write paths. The appointment-linked branch also has its own privileged-role bypass, so a correction must check both patient and appointment facility against TEST-0001 for designated test users while preserving non-test admin/IT-admin behavior. The caller contract and appointment facility semantics were inspected in the follow-up review; a narrowly scoped forward-only candidate is now recorded below. Controlled-identity behavior tests remain required before release.

### Verification limits and next actions

- Live catalog/ACL/function inspection only; no SQL mutation was performed.
- No clean disposable replay or pgTAP execution has been run.
- The migration identity/provenance blockers remain unresolved; this candidate is not deployed.
- Review all remaining insurance RPC callers and UI access patterns before release.
- Add behavior-level tests for test-user facility isolation in visit-coverage activation, including appointment-linked and appointment-free paths, privileged test identities, and non-test global administrator behavior.
- Re-run ACL checks after a disposable replay and verify that the intended authenticated RLS policies still govern insurer/tariff CRUD.


## 2026-12-03 visit-coverage activation test-facility correction

The live `activate_patient_visit_coverage(uuid,text,uuid,date)` definition was inspected again, together with its Accounts caller and appointment-creation path. The Accounts caller passes no appointment; the appointment workflow passes the newly created appointment ID. The RPC locks and validates the patient and, when supplied, the appointment before creating/upserting the daily authorization.

Added:
- `supabase/migrations/20261203130000_enforce_visit_coverage_test_facility_boundary.sql`
- `scripts/visit-coverage-test-facility-boundary-contract.mjs`
- npm script `test:visit-coverage-test-facility-boundary`

The replacement preserves the RPC signature, return type, SECURITY DEFINER property, empty search_path, authenticated-only execute grant, staff role allowlist, patient/appointment row locks, coverage lookup and daily upsert behavior. It evaluates `hms_current_user_is_test_user()` and resolves the active `TEST-0001` facility before admin/IT-admin facility exceptions. Designated test users must have both the patient and any linked appointment attributed to TEST-0001. A missing active TEST-0001 facility fails closed. Non-test admin/IT-admin retain the previous cross-facility behavior; ordinary staff retain the active-facility checks.

The source contract is registered as `npm run test:visit-coverage-test-facility-boundary` and checks the critical ordering, both facility comparisons, fail-closed behavior, preserved upsert, search_path and RPC grants. It has not yet been executed. It is not a substitute for behavior-level database tests using controlled test identities.

### Release status

- The insurance privilege migration, 19-assertion pgTAP contract, visit-coverage correction and static source contract are source candidates on the governance branch.
- No live Supabase function, ACL, schema, row or test-mode configuration was changed.
- Neither the insurance pgTAP contract nor the visit-coverage source contract has been executed.
- No clean PostgreSQL 17 disposable replay has run; historical migration provenance and duplicate-version blockers remain release gates.

## Pharmacy workspace TEST-0001 isolation — forward-only candidate — 2026-12-03

A read-only review of the hosted `public.get_pharmacy_workspace(integer)` SECURITY DEFINER function and its `src/pages/Pharmacy.tsx` caller identified a test-mode boundary gap. The RPC checked administrator and system-superuser roles for global patient/prescription scope and unassigned inventory, but did not evaluate `hms_current_user_is_test_user()` before those data-scope decisions. A designated test administrator could therefore receive pharmacy workspace data beyond TEST-0001.

Added the forward-only source candidate and regression contracts:

- `supabase/migrations/20261203140000_enforce_pharmacy_workspace_test_facility_boundary.sql`
- `supabase/tests/database/pharmacy_workspace_test_facility_boundary_contract.sql`
- `scripts/pharmacy-workspace-test-facility-boundary-contract.mjs`

The replacement preserves the RPC signature, SECURITY DEFINER mode, empty search_path, role gates, result shape, pharmacy department checks, expiry filtering, global medication catalogue reference-data behavior and authenticated/service-role execution. For designated test users it resolves TEST-0001 before role-based data scope, fails closed if that facility is unavailable, constrains patient, prescription, dispensing-plan, inventory and POS results to that facility, and suppresses unassigned inventory. Ordinary non-test administrator behavior remains unchanged.

The source contract is registered as `npm run test:pharmacy-workspace-test-facility-boundary` and included in the aggregate `npm test` chain. The pgTAP contract declares nine assertions covering signature, ACLs, search_path, test-user detection, fail-closed facility resolution and facility-scoped result predicates.

**Verification state: SOURCE CANDIDATE ONLY.** The source files and package registration were committed to the governance branch. The Node source contract has not yet been executed, and the pgTAP contract has not been run against a clean PostgreSQL 17/Supabase replay. The live function was inspected read-only; no hosted schema, data, ACL, configuration or migration ledger was changed. Historical migration reconciliation and production release gates remain blocked.

## Shared TEST-0001 facility-helper inconsistency — next high-priority review — 2026-12-03

A read-only review of the hosted facility-context helpers found a broader inconsistency that must be resolved before treating TEST-0001 isolation as complete:

- `public.current_user_facility_id()` checks the `system_superuser` role before `hms_current_user_is_test_user()`. A designated test superuser therefore receives its stored active facility instead of being unconditionally bound to TEST-0001.
- `public.set_active_facility_context(uuid)` explicitly exempts `system_superuser` from its test-facility selection restriction. A designated test superuser can select a non-test facility.
- `public.current_user_has_facility_access(uuid)` expresses test-user restriction as one OR branch, followed by `has_facility_access(...)` and a private data-scope branch. The live `has_facility_access` helper independently grants system-superuser access to any facility, so the OR expression does not enforce the test boundary for a test superuser. Its test branch also treats a NULL facility as allowed.
- The three functions are owned by postgres, SECURITY DEFINER, and currently executable by authenticated and service_role but not anon. Their live search_path settings are present; no ACL change is indicated by this finding.

The helper is used by multiple SECURITY DEFINER RPCs, including clinical-result reads/acknowledgements, pending appointment/referral worklists and referral transitions. A lexical caller inventory found eleven public SECURITY DEFINER callers in addition to the helper itself. Some callers already apply a separate patient facility assertion or an explicit test-user condition; others rely on this helper or have legacy NULL-facility fallback branches. Therefore, changing the shared helper without reviewing those caller semantics could unintentionally widen or narrow access to unattributed legacy records.

**Disposition: documented, not yet patched.** The next implementation tranche is to inspect each caller's treatment of NULL/unattributed facility rows and test-user identity, then update the shared helpers with a single fail-closed TEST-0001 branch and add controlled-identity database regression coverage. The intended outcome is that even a designated system superuser test account cannot select or read non-TEST-0001 operational data, while ordinary non-test system-superuser cross-facility behavior remains unchanged. No live helper, facility selection, schema, data or ACL was changed by this review.

## Shared TEST-0001 facility-helper correction — forward-only candidate — 2026-12-03

The follow-up caller review confirmed that the issue crossed the shared helpers and four clinician-result RPCs. The hosted helper definitions and ACLs were read-only inspected before authoring a candidate.

Added:

- `supabase/migrations/20261203150000_enforce_test_user_facility_helper_boundaries.sql`
- `supabase/tests/database/test_user_facility_helper_boundaries_contract.sql`
- `scripts/test-user-facility-helper-boundaries-contract.mjs`
- npm script `test:test-user-facility-helper-boundaries`, included in the aggregate `npm test` chain.

The migration replaces five shared functions:
- `current_user_facility_id()` now resolves TEST-0001 before the system-superuser branch.
- `has_facility_access(uuid,uuid)` makes an enabled test identity's TEST-0001 comparison exclusive; it cannot fall through to the system-superuser grant.
- `current_user_has_facility_access(uuid)` uses a fail-closed TEST-0001 branch, including rejecting NULL facility IDs.
- `private.current_user_has_facility_data_scope(uuid,text)` applies the same exclusive, non-NULL test boundary before administrator and data-sharing scopes.
- `set_active_facility_context(uuid)` rejects a missing TEST-0001 configuration and rejects any other facility for test users, including system superusers.

It also replaces `get_clinician_imaging_results(integer)`, `get_clinician_lab_results(integer)`, `acknowledge_imaging_result(uuid)`, and `acknowledge_lab_result(uuid)`. Their legacy ownership fallback for completely unattributed records remains available to ordinary users but is disabled for designated test users, so NULL facility lineage cannot bypass the shared test boundary.

The migration restores the live catalog's intended execute audiences: current-user facility resolver authenticated/service_role; user-specific `has_facility_access` service_role only; current-user access authenticated/service_role; private data-scope helper authenticated only; active-facility setter and four clinical-result RPCs authenticated/service_role. Anonymous execution remains denied. Existing SECURITY DEFINER ownership and search_path properties are preserved; the critical helpers retain their pinned search paths.

The pgTAP contract declares 18 assertions covering signatures, test-first helper structure, NULL fail-closed behavior, active-facility restriction, clinical-result fallback restrictions, ACLs and critical search_path settings. The Node source contract checks migration structure and the caller-specific fallback protections.

**Verification state: SOURCE CANDIDATE ONLY.** The source files and package registration were committed to the governance branch. The source script and pgTAP contract have not been executed. No controlled test identity has been impersonated, and no live function, ACL, active-facility selection, schema, data, test-mode configuration or migration ledger was changed. A clean PostgreSQL 17 replay remains blocked by unresolved historical migration collisions; no production deployment is authorized.



## Insurance and billing RPC follow-up — read-only catalog review — 2026-12-03

A risk-ranked read-only pass inspected the live definitions and effective authenticated EXECUTE status of insurance, billing, invoice, payment and coverage SECURITY DEFINER functions. The following are concrete review items; lexical absence of a facility helper is not by itself proof of an exploitable defect.

### High-priority cross-facility read candidates

- `get_insurance_claim_reconciliation_context(uuid[])` requires admin/accountant role but returns claim, patient-linked insurer and invoice insurance totals for the supplied claim IDs—or all matching claims when the argument is NULL. The function body contains no patient-facility assertion or active-facility predicate. Because authenticated callers can execute it, verify whether admin/accountant is intentionally a global role for this reconciliation screen. If not, scope each claim through the existing patient facility assertion and apply TEST-0001 isolation before returning any row.
- `get_missing_billing_tariffs(uuid)` requires admin/accountant/front-desk role and returns open invoice items with missing tariffs. A NULL patient argument means all patients; the body has no facility predicate or patient facility assertion. Confirm whether the UI intentionally offers a global cross-facility queue. If not, require active facility context for ordinary staff and apply the shared patient assertion/test boundary to every returned patient.
- `get_patient_invoice_summary(integer)` is a self-service RPC that selects a patient by `user_id = auth.uid()` or matching JWT email and returns that patient's invoices. It has no explicit TEST-0001 check or call to `assert_patient_facility_context`. The live assertion helper already evaluates test identity before admin/IT-admin exceptions, so this RPC should use that established patient boundary after resolving the patient profile, while preserving the self-service identity/email matching behavior.

### Write-path review candidates

- `reconcile_insurance_claim_to_invoice(uuid)` is admin/accountant-gated and locks a claim, verifies that its invoice belongs to the same patient, recalculates insurer linkage and approved amount, then updates the claim. It does not call `assert_patient_facility_context` and does not compare claim, invoice and patient facility IDs. This is a concrete candidate for the same patient/facility/invoice lineage checks already used by `transition_insurance_claim_canonical` and `update_insurance_claim_financials`.
- `reconcile_discharge_billing(uuid)` is admin/accountant-gated and processes an accountant notification, calls `prepare_patient_billable_items`, marks the notification read and writes an audit event without an explicit patient facility assertion in its own body. The outer `create_discharge_insurance_claim` eventually calls `create_insurance_claim_draft`, which asserts patient facility context; however, the reconciliation RPC is independently exposed and must be reviewed on its own ACL and callers. Do not assume the later claim-draft assertion protects direct calls to the reconciliation function.
- `create_discharge_insurance_claim(uuid,text,text)` delegates final claim creation to `create_insurance_claim_draft`, which calls `assert_patient_facility_context` and validates invoice patient/facility lineage. Its intermediate billing reconciliation call occurs before that assertion, but the enclosing transaction aborts if draft creation fails. The separately callable reconciliation RPC remains the stronger concern above.

### Existing controls confirmed

- `assert_patient_facility_context(uuid)` is already a fail-closed patient boundary: it rejects NULL/unattributed patient facility, resolves TEST-0001 before admin/IT-admin cross-facility exceptions, and otherwise requires active facility context for non-global users.
- `create_insurance_claim_draft(...)`, `transition_insurance_claim_canonical(...)`, `update_insurance_claim_financials(...)`, `update_insurance_case(...)`, `set_patient_insurance_company(...)`, invoice payment selection and tariff adjustment paths call the patient facility assertion.
- `patient_coverage_details(uuid)` checks patient facility and active facility for ordinary staff but has an admin/IT-admin cross-facility branch without its own explicit test-user branch. Its safety currently depends on the shared facility helper semantics and should be rechecked after the TEST-0001 helper candidate is validated.
- Insurance company and service tariff maintenance functions are global configuration operations by design candidates; they should not be forced through patient facility predicates without confirming the product's intended global payer/catalogue model.

### Disposition and next implementation gate

No SQL migration was authored from this pass. The correct boundary for the two global billing queues depends on whether admin/accountant/front-desk roles are intentionally global in the application and on their actual UI callers. The self-service invoice summary and claim-to-invoice reconciliation have clearer candidate fixes, but should be implemented only after fetching their exact source callers, ACLs, dependent helpers and the current branch head, then adding source contracts plus controlled-identity pgTAP coverage.

No live function, ACL, schema, row, Auth setting or migration ledger was changed. No production SQL was applied. These observations are read-only catalog findings and do not clear the historical migration identity or clean-replay gates.


## Patient invoice and claim reconciliation facility boundaries — forward-only candidates — 2026-12-03

The UI caller review confirmed that `PatientPortal.tsx` and `Billing.tsx` call `get_patient_invoice_summary` for the authenticated patient's own invoices. `InsuranceClaims.tsx` supplies a bounded list of claim IDs to `get_insurance_claim_reconciliation_context` and invokes `reconcile_insurance_claim_to_invoice` for one claim at a time.

Added:
- `supabase/migrations/20261203160000_harden_patient_invoice_and_claim_reconciliation_facility_boundaries.sql`
- `supabase/tests/database/patient_invoice_claim_facility_boundaries_contract.sql`
- `scripts/patient-invoice-claim-facility-boundaries-contract.mjs`

The invoice summary retains its existing exact-user-first and unlinked-email self-service identity resolution and response shape. It now checks designated test identities before returning invoice data, resolves TEST-0001, fails closed if that facility is unavailable and rejects a patient profile assigned to another facility. Ordinary patient self-service is not forced to set a staff active-facility context.

Claim-to-invoice reconciliation retains its admin/accountant role gate, claim lock, closed-claim protection, insurer inheritance, insurance-total calculation, approval cap, audit event and return type. It now calls `assert_patient_facility_context` before mutation, share-locks the invoice, validates patient/invoice/claim facility lineage, and scopes eligible-insurer fallback to the authorized facility.

A 14-assertion pgTAP contract covers function presence, TEST-0001 enforcement, self-service identity preservation, claim/invoice lineage, row locks and execute ACLs. The Node source contract is registered as `test:patient-invoice-claim-facility-boundaries` and added to the aggregate `npm test` chain.

**Verification state: SOURCE CANDIDATE ONLY.** Neither contract has been executed. No controlled test identity has been used, no clean PostgreSQL 17 replay has run, and no live database function, ACL, schema, row or migration ledger was changed. The global billing queue findings remain open pending confirmation of intended role scope and UI behavior. Historical migration reconciliation and production deployment gates remain blocked.


## Facility-scoped missing-tariff worklist — forward-only candidate — 2026-12-03

The UI caller `BillingTariffAdjustments.tsx` invokes `get_missing_billing_tariffs` with a NULL patient filter for its default “All patients” view. The page is restricted to admin/accountant UI roles, but the live SECURITY DEFINER RPC returned matching open invoice items without a facility predicate. The downstream tariff-adjustment write RPC already calls `assert_patient_facility_context`; that does not prevent the worklist read itself from exposing another facility's patient/service details.

Added:
- `supabase/migrations/20261203170000_scope_missing_billing_tariff_worklist_to_facility.sql`
- `supabase/tests/database/missing_billing_tariff_facility_contract.sql`
- `scripts/missing-billing-tariff-facility-contract.mjs`

The replacement preserves the RPC signature, return columns, role gate, patient filter, open-invoice filter, service-order lateral lookup and pinned search_path. It joins the patient row, requires a non-null invoice facility, requires invoice and patient facility attribution to match, and applies `current_user_has_facility_access(i.facility_id)`. This intentionally depends on the preceding shared TEST-0001 facility-helper correction; test identities must remain confined to TEST-0001 even when they hold an elevated role. Admin global scope remains governed by the shared helper's existing policy for non-test administrators.

The database contract declares nine assertions covering function signature, helper use, NULL facility rejection, invoice/patient lineage, preserved filters, ACLs and search_path. The Node source contract is registered in `package.json` and the aggregate `npm test` chain.

### Discharge billing delegation clarification

The earlier concern about `reconcile_discharge_billing` is narrowed after inspecting its live callee: it always invokes `prepare_patient_billable_items`, and that helper calls `assert_patient_facility_context(_patient_id)` before invoice locking or billing materialization. The outer reconciliation transaction therefore inherits this patient facility guard before it updates the accountant notification. The direct helper-mediated path is not currently a separate missing facility assertion; retain it in the caller-level regression suite rather than adding a redundant wrapper patch.

**Verification state: SOURCE CANDIDATE ONLY.** Neither the new source contract nor pgTAP test has been executed. No controlled test identity, clean PostgreSQL 17 replay or hosted migration was run. No live function, ACL, schema, data or migration ledger was changed. The candidate depends on the shared helper migration and remains blocked by unresolved historical migration provenance.


## Insurance claim reconciliation context facility scope — forward-only candidate — 2026-12-04

A live catalog review found that `get_insurance_claim_reconciliation_context(uuid[])` enforced an admin/accountant role check but did not independently constrain claim rows to the caller's facility. The UI first loads claims through the operational-workspace Edge Function and then passes those IDs to this RPC; that prior filter is not a security boundary because the SECURITY DEFINER RPC is directly callable with arbitrary IDs by an authenticated admin/accountant.

Added:
- `supabase/migrations/20261204100000_scope_insurance_claim_reconciliation_context_to_facility.sql`
- `supabase/tests/database/insurance_claim_reconciliation_context_facility_contract.sql`
- `scripts/insurance-claim-reconciliation-context-facility-contract.mjs`

The candidate preserves the RPC signature, return columns, role gate, SECURITY DEFINER mode, pinned empty search_path and authenticated/service-role execution. It joins the canonical invoice and requires invoice patient lineage to match the claim. For non-global callers it resolves claim/invoice/patient facility attribution, rejects conflicting lineage, and applies `current_user_has_facility_access` inside the RPC. Only a non-test admin with no active facility retains the existing global administrator view; designated test identities cannot use that bypass. Eligible insurance-case fallback and invoice-item totals are matched to the resolved invoice/patient facility to avoid crossing facility data while assembling the context.

The pgTAP contract declares 13 assertions for function shape, role gate, invoice lineage, facility authorization, test-user exclusion, facility-matched insurer/item reads and ACLs. The Node source contract is registered in `package.json` and added to the aggregate `npm test` chain.

**Verification state: SOURCE CANDIDATE ONLY.** The Node contract and pgTAP test have not been executed. No controlled identity was used, no clean PostgreSQL 17 replay was run, and no live database function, ACL, schema, data or migration ledger was changed. The candidate depends on the preceding TEST-0001 facility-helper correction and remains blocked by historical migration provenance and clean-replay gates.


## Patient coverage read TEST-0001 boundary — forward-only candidate — 2026-12-04

A fresh live definition review of `patient_coverage_details(uuid)` found that it enforces patient facility context for ordinary staff but skips the shared patient facility assertion for admin and IT-admin callers. Because this function is SECURITY DEFINER and returns payer/coverage information, an elevated test identity could otherwise use the admin exception to request coverage data for a patient outside TEST-0001. The function is called by visit-coverage activation, so the read path should enforce the same test-facility boundary independently.

Added:
- `supabase/migrations/20261204110000_enforce_test_facility_scope_in_patient_coverage_details.sql`
- `supabase/tests/database/patient_coverage_test_facility_contract.sql`
- `scripts/patient-coverage-test-facility-contract.mjs`

The candidate preserves the role allowlist, return shape, active coverage and expiry filter, SECURITY DEFINER mode, pinned search_path and authenticated/service-role execute access. It invokes `assert_patient_facility_context(_patient_id)` after confirming patient existence and facility attribution, before the admin/IT-admin cross-facility exception. The shared assertion resolves TEST-0001 first for test identities while retaining the existing non-test global administrator behavior.

The pgTAP contract declares eight assertions for function shape, shared facility assertion, fail-closed attribution, role gates, expiry filter and ACLs. The Node source contract is registered in `package.json` and added to the aggregate `npm test` chain.

### Pharmacy Goods Receipt integrity review — implementation gate retained

The hosted catalog confirms that `pharmacy_goods_receipts` has no facility column, while `pharmacy_inventory` is facility-attributed. The historical repository migration `20260503020500_53bc6e13-7a59-4b5a-87b9-dd5e8ac01223.sql` contains an approval trigger that increments stock on an approval transition, but the hosted project does not show that trigger/function. The old trigger also does not establish receipt-to-inventory facility lineage or an immutable, unique stock-posting record. The current inventory create/update RPCs accept stock quantities directly, so merely adding a receipt trigger would not close the stock-adjustment bypass.

No Goods Receipt migration was added in this tranche. The workflow remains blocked pending a verified design covering facility-attributed receipts, batch/expiry linkage, maker-checker separation, one-time posting under concurrency, immutable compensating stock movements, and controlled migration of existing stock balances. Do not revive the historical trigger in isolation.

**Verification state: SOURCE CANDIDATE ONLY.** The new Node contract and pgTAP test have not been executed. No controlled test identity, clean PostgreSQL 17 replay or hosted migration was run. No live database function, ACL, schema, data or migration ledger was changed. Historical migration provenance and clean-replay gates remain in force.
 



## Invoice payment reference replay and open-invoice boundary — forward-only candidate — 2026-12-04

A read-only review of the hosted `pay_selected_invoice_items(uuid,uuid[],text,text)` definition and its `Billing.tsx` caller found two mismatches with the repository's expected payment contract:

- The hosted RPC has a unique partial index on `(invoice_id, lower(trim(reference)))`, but it does not implement the idempotent replay branch asserted by `security_access_contract.sql`. A retry with the same external reference is rejected by the unique index instead of returning the original payment, while the caller currently treats any RPC error as a failed collection.
- The hosted RPC locks the invoice and selected invoice items and validates patient/item facility lineage, but the live definition does not reject a new payment against an invoice whose status is already `paid` or otherwise closed. The invoice-total trigger derives `pending`, `partially_paid`, or `paid` from payment rows; the explicit open-state guard is still required at the collection boundary.

The UI passes the user-entered payment reference through `_reference`; it does not generate a separate request token. The hosted unique index is per invoice and normalized reference. The current `payments` trigger fills facility lineage from the patient and the payment row defaults to `completed`.

Added forward-only source candidate:
- `supabase/migrations/20261204120000_harden_invoice_payment_reference_idempotency_and_open_state.sql`
- `supabase/tests/database/invoice_payment_reference_idempotency_contract.sql`
- `scripts/invoice-payment-reference-idempotency-contract.mjs`

The candidate preserves the RPC signature, JSON result shape, SECURITY DEFINER mode, role gate, method allowlist, item locking, facility checks, service-order release behavior and authenticated/service-role execution. It serializes by invoice lock, returns the original payment only when the normalized reference, method, patient/facility lineage and exact invoice-item allocation set match, rejects reference reuse with different or incomplete transaction details, and restricts new collections to `pending` or `partially_paid` invoices. Blank references retain existing behavior and are not claimed to be idempotent. The partial unique index remains the final duplicate-reference race guard.

The pgTAP contract declares ten catalog/definition/ACL assertions. The Node source contract is registered in the package scripts and aggregate test chain.

**Verification state: SOURCE CANDIDATE ONLY.** Neither the Node contract nor pgTAP test has been executed. No test payment, disposable PostgreSQL 17 replay, controlled role session or hosted migration was run. No live payment, invoice, schema, ACL or migration-ledger data was changed. The candidate remains blocked by the unresolved historical migration inventory and clean-replay gates.


## Discharge insurance claim facility and active-replay boundary — forward-only candidate — 2026-12-04

A read-only review of the hosted `create_discharge_insurance_claim(uuid,text,text)` wrapper, its underlying billing helpers, and the `insurance_claims_invoice_active_unique_idx` index found a mismatch:

- The unique index permits only one active claim per invoice and treats both `voided` and `rejected` claims as inactive.
- The wrapper searched by both invoice and payer and excluded only `voided`. A rejected claim could therefore be returned as if it were still active, while an active claim for a different payer could be missed and lead to a unique-index failure.
- The wrapper relied on downstream billing functions for patient facility enforcement instead of asserting the patient/test-facility boundary directly.
- Hosted admissions currently include two records with unresolved facility lineage: one has no facility and one does not match its patient's facility. No data was changed. The candidate intentionally fails closed for a discharge admission unless its facility exactly matches the patient facility; those records require separately evidenced reconciliation before this workflow can succeed for them.

Added source candidate:
- `supabase/migrations/20261204130000_harden_discharge_claim_facility_and_active_replay_boundary.sql`
- `supabase/tests/database/discharge-claim-facility-replay-contract.sql`
- `scripts/discharge-claim-facility-replay-contract.mjs`

The candidate preserves the wrapper signature, SECURITY DEFINER mode, empty pinned search_path, role gate, handoff lock, reconciliation helper, claim-draft creation, audit event and return shape. It adds direct patient facility assertion, admission/patient facility matching, invoice row locking and invoice/patient/facility lineage validation. Existing active claims must also match the same patient and facility before they can be returned. Active-claim replay now follows the hosted unique-index predicate: it considers all non-voided/non-rejected claims for the invoice, returns the existing claim only for the same payer, rejects a different payer explicitly, and permits a new draft after rejection or voiding.

The pgTAP contract declares twelve definition/catalog/ACL assertions. The Node source contract is registered in package scripts and the aggregate test chain.

**Verification state: SOURCE CANDIDATE ONLY.** Neither the Node contract nor pgTAP contract has been executed. No discharge claims, invoices, admissions, notifications, ACLs, hosted functions or migration-ledger entries were modified. The candidate remains blocked by historical migration provenance and clean PostgreSQL 17 replay gates.


## 2026-12-04 — insurance claim event relation runtime blocker

A read-only hosted catalog check found that `public.insurance_claim_events` does not exist, while the live `transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text)` function inserts into that relation after changing claim state. The claim-transition RPC therefore has a missing runtime dependency and may fail when invoked. The repository's historical creator is embedded in migration `20260912024500_global_hims_inpatient_emergency_theatre_insurance.sql`, which is part of the already-blocked duplicate-version/schema-conflict group; replaying that large migration is not a safe repair.

A narrowly scoped forward-only candidate, `20261204140000_restore_insurance_claim_event_relation.sql`, recreates only the event relation's historically declared columns and claim/time index. It enables RLS, permits authenticated read-only access only for permitted roles with facility access to the parent claim, and reserves writes for trusted workflow functions/service role. The candidate includes a 10-assertion pgTAP contract and a Node source contract.

The hosted database was not changed. The migration candidate, Node contract and pgTAP contract have not been executed. Deployment remains blocked pending migration provenance reconciliation and clean PostgreSQL 17 replay. This candidate does not resolve the separate need for structured payer remittance/settlement evidence before a claim can be marked paid.


## 2026-12-04 — insurance settlement evidence gap

A read-only review of the hosted `update_insurance_claim_financials(uuid,numeric,numeric,text,text)` definition and `src/pages/InsuranceClaims.tsx` confirms that Accounts users can edit `amount_paid` directly. The live `transition_insurance_claim_canonical` RPC also accepts a caller-supplied paid amount and can move an approved claim to `paid` when that amount is positive. The hosted schema has no remittance or claim-settlement relation, and no settlement RPC was found. Therefore the current workflow records a paid total without a linked payer remittance/evidence record.

The current hosted claims aggregate returned one draft claim and no recorded paid amount. This is a small current dataset, not evidence that historical settlement data is complete or that future direct edits are safe. Both claim mutation RPCs are SECURITY DEFINER, authenticated-executable, anon-non-executable, and have a pinned `pg_catalog, public` search_path.

Do not solve this by merely making the UI field read-only: the database RPCs remain callable directly. The next design must add a facility-attributed, append-only settlement ledger with a unique payer-reference/idempotency boundary, evidence reference, payment date/method, approved-balance cap, and function-only writes. Claim `amount_paid` should be derived from ledger totals; `paid` should be reached only when the approved amount is fully settled. Existing non-zero `amount_paid` values, if discovered in a larger/authoritative dataset, require explicit reconciliation before enforcement. No settlement schema or RPC was staged in this tranche because the existing workflow has no verified evidence-storage contract.

No claim rows, functions, ACLs, migration ledger entries, or hosted schema were changed.


## 2026-12-04 — insurance claim paid-amount write boundary

A forward-only candidate, `20261204150000_lock_insurance_claim_paid_amount_to_settlement.sql`, preserves both live claim RPC signatures while rejecting caller-supplied changes to `amount_paid`. The transition RPC refuses `paid` status until a verified insurer settlement workflow exists. It preserves role checks, patient/facility assertions, claim state ordering, audit/event insertion, SECURITY DEFINER mode, pinned search_path and authenticated/service-role execution.

The Insurance Claims UI no longer presents a manually editable paid-amount field and no longer offers the paid status as a direct status transition. The existing paid total remains visible as a read-only value. The page passes a null paid-amount argument to retain RPC signature compatibility.

A 12-assertion pgTAP contract and Node source contract were added and registered in the aggregate test chain. These contracts have not been executed. This migration depends on the preceding candidate `20261204140000_restore_insurance_claim_event_relation.sql`; both remain unapplied. The hosted database, claim rows, ACLs and migration ledger were not changed.


## 2026-12-04 — pharmacy goods-receipt runtime and access boundary

A fresh read-only hosted catalog check confirms `public.pharmacy_goods_receipts` has no facility column, no goods-receipt approval trigger, and no `public.apply_goods_receipt()` function. The relation currently has zero rows. The historical migration candidate `20260503020500_53bc6e13-7a59-4b5a-87b9-dd5e8ac01223.sql` describes a status-transition trigger that posts stock on approval, but that function/trigger is absent from the hosted project. Its earlier migration identity is outside the current hosted ledger window and its source cannot be treated as verified deployed history.

The hosted relation still has effective anon SELECT/INSERT/UPDATE/DELETE/TRUNCATE privileges and authenticated INSERT/UPDATE/DELETE privileges. RLS policies target authenticated users for clinical read and pharmacist/admin writes, but the table has no facility attribution, so its row policies cannot prove facility ownership. RLS does not protect TRUNCATE. No verified goods-receipt UI caller or RPC was found in the current repository search; the bulk-import caller explicitly directs users to Goods Receipt for stock additions but creates inventory records through a separate inventory RPC rather than inserting receipts.

The inventory table has 10 rows, five with NULL facility attribution. No rows were changed. Because there is no receipt facility lineage, no immutable stock-posting ledger, no verified application write path, and existing inventory has unresolved facility attribution, a narrow ACL-only or trigger-only patch would be unsafe and could either break an unknown caller or post stock against the wrong facility.

Required implementation path remains: establish receipt facility at creation from the authenticated active facility; require a facility-owned inventory target; create receipts as pending without stock mutation; approve through a locked, idempotent RPC that writes one immutable stock movement; reject/cancel without posting; use compensating movements for corrections; remove direct client DML and broad anon ACLs after the complete replacement RPC/UI path is ready; reconcile the five unattributed inventory rows under an evidence-backed process. No schema, ACL, trigger, inventory, or receipt changes were made in this review.
