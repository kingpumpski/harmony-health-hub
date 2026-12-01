# Migration collision source review: 20260914170000

Reviewed against governance-branch source and later insurance, triage and medication-administration migrations. Source review only; hosted execution provenance and live catalog state are not established.

## Sources

- `20260914170000_clinical_insurance_case_direct_mutation_hardening.sql`
- `20260914170000_clinical_triage_medication_mutation_hardening.sql`

These sources address separate clinical domains and should both be preserved.

## Insurance-case mutation

The first source revokes direct authenticated DML on `insurance_cases`, revokes PUBLIC execution on the seven-argument `update_insurance_case` RPC, and grants authenticated execution. The later `20260923210000_tighten_insurance_case_mutation_authority.sql` narrows the function's role check to admin/accountant because it can alter claim status and financial amounts. The reviewed later definition still uses SECURITY DEFINER with `search_path=public`, and does not visibly constrain the target case by active facility.

This is a priority catalog/source follow-up: verify whether a later facility-scope migration replaces this exact function; otherwise check UI caller expectations and add facility context in a forward-only repair. Also verify amount/status transition validation and audit coverage, since the function changes adjudication values.

## Triage and medication-administration mutation

The second source revokes authenticated direct DML on `triage_assessments` and `medication_administrations`, and exposes explicit authenticated RPCs for recording triage, scheduling, transitioning and reopening medication administrations.

Later triage migrations add patient-scoped history, clinical reference coverage, priority authority, table API lockdown, offline idempotency, vital-sign requirement parity and replay race safety. A later medication migration reconciles inventory schema assumptions.

Important validation:
- Verify the final triage RPC and offline-sync function definitions preserve server-side vital validation, authorized priority changes, patient/facility scope and idempotency under concurrent retries.
- Verify all medication-administration transitions are facility/patient/prescription scoped and preserve medication safety checks and audit history.
- Confirm direct DML remains revoked while authenticated SELECT and approved RPC EXECUTE are preserved.
- Inspect the final RPC signatures and frontend callers after later overload/replacement migrations.

## Disposition

`ordered_partial_order_review`: preserve both migrations. The shared timestamp remains unresolved for hosted identity/provenance. The insurance-case facility boundary and final SECURITY DEFINER search_path/ACL deserve priority; triage/medication require final catalog and replay tests. No hosted database change or database test is claimed.