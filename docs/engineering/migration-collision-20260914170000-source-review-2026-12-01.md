# Migration collision source review: 20260914170000

Reviewed against governance-branch source and later insurance, triage and medication-administration migrations. Source review only; hosted execution provenance and live catalog state are not established.

## Sources

- `20260914170000_clinical_insurance_case_direct_mutation_hardening.sql`
- `20260914170000_clinical_triage_medication_mutation_hardening.sql`

These sources address separate clinical domains and should both be preserved.

## Insurance-case mutation

The first source revokes direct authenticated DML on `insurance_cases`, revokes PUBLIC execution on the seven-argument `update_insurance_case` RPC, and grants authenticated execution. The later `20260923210000_tighten_insurance_case_mutation_authority.sql` narrows the function's role check to admin/accountant because it can alter claim status and financial amounts. The earlier `20260923210000` definition does use SECURITY DEFINER with `search_path=public` and has no target-facility check. However, the later `20261003111500_harden_insurance_claim_facility_boundaries.sql` does replace this exact seven-argument function dynamically: it locks the insurance case, obtains its patient/facility, calls `assert_patient_facility_context`, and rejects unresolved or mismatched facility attribution. It also pins `search_path` to `pg_catalog, public`, revokes PUBLIC/anon and grants authenticated EXECUTE.

A source-level defect was found in that later migration: it attempts to add the three local variables by replacing the literal `DECLARE v public.insurance_cases;`, while the original function declaration is multiline (`DECLARE` followed by `v public.insurance_cases;`). That replacement therefore does not match the source definition. The generated function body references undeclared variables. A new forward-only repair at `20261201140000_repair_insurance_case_facility_rpc_declaration.sql` uses a whitespace-aware, fail-closed declaration rewrite, verifies the facility guard, and reasserts search_path and EXECUTE ACLs. A source contract is wired into `test:insurance-claim-facility`.

The repair is source-reviewed only. Execute the new Node contract and validate the final function definition, runtime facility denial/allow cases, role ACLs, and clean/upgrade replay in disposable PostgreSQL before declaring this issue closed. Also verify amount/status transition validation and audit coverage, since the function changes adjudication values.

## Triage and medication-administration mutation

The second source revokes authenticated direct DML on `triage_assessments` and `medication_administrations`, and exposes explicit authenticated RPCs for recording triage, scheduling, transitioning and reopening medication administrations.

Later triage migrations add patient-scoped history, clinical reference coverage, priority authority, table API lockdown, offline idempotency, vital-sign requirement parity and replay race safety. A later medication migration reconciles inventory schema assumptions.

Important validation:
- Verify the final triage RPC and offline-sync function definitions preserve server-side vital validation, authorized priority changes, patient/facility scope and idempotency under concurrent retries.
- Verify all medication-administration transitions are facility/patient/prescription scoped and preserve medication safety checks and audit history.
- Confirm direct DML remains revoked while authenticated SELECT and approved RPC EXECUTE are preserved.
- Inspect the final RPC signatures and frontend callers after later overload/replacement migrations.

## Disposition

`ordered_review_with_validation_blockers`: preserve both migrations. The shared timestamp remains unresolved for hosted identity/provenance. The insurance-case facility boundary has a forward-only source repair for a declaration-rewrite defect, but runtime validation remains pending; triage/medication require final catalog and replay tests. No hosted database change or database test is claimed.