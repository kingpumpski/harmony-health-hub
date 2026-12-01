# Duplicate migration source review: 20260912250000 — laboratory lockdown and HIMS ACL finalization

## Scope

Static review of the two migrations sharing version `20260912250000`:

- `20260912250000_lab_direct_write_lockdown.sql`
- `20260912250000_reconciliation_finalization.sql`

Also traced the temporary laboratory compatibility grants, earlier global HIMS write lockdown, later nursing schema repair and ACL repair, nursing RPC definitions, UI/Edge Function callers, and the existing pgTAP privilege contract.

This is source review only. It does not establish which migration body was recorded or executed in the hosted Supabase project.

## Finding: two distinct, cumulative ACL changes

The files have overlapping but non-identical responsibilities.

### Laboratory lockdown

The laboratory migration:
- Revokes authenticated INSERT/UPDATE/DELETE on `lab_orders` and `lab_results`, superseding the transitional compatibility grants from `20260912205000_clinical_write_compatibility.sql`.
- Also explicitly revokes authenticated UPDATE on `lab_orders` to close catalogue-link direct mutation.
- Revokes anon EXECUTE on `collect_lab_sample`, `enter_lab_result`, `approve_lab_result`, and `attach_lab_catalogue_to_order`.

The later reconciliation migration repeats the table DML revokes but does not restore the anon RPC grants. Both are needed to preserve the complete intended ACL sequence; they are not interchangeable.

### HIMS reconciliation finalization

The finalization migration revokes authenticated INSERT/UPDATE/DELETE on:
- Emergency, theatre and transfusion records.
- Insurance claims.
- Nursing care plans and handovers.
- Ward units and beds.
- Medication administrations.
- Prescriptions.

It explicitly restores authenticated SELECT on the affected HIMS tables and laboratory tables. RLS remains responsible for row visibility. This is additive to the earlier HIMS direct-write lockdown and does not change RLS policies.

## Nursing ACL chronology

The original HIMS direct-write lockdown at `20260912042000` already revokes authenticated DML on nursing care plans and handovers and grants authenticated EXECUTE on the initial nursing workflow RPCs.

Later forward-only reconciliation is still necessary because the canonical handover RPC expects `nursing_shift_handovers.ward_id`, while the canonical live schema snapshot did not prove that column/FK existed. The branch adds:

1. `20261127100200_restore_nursing_handover_ward_link.sql`: restores nullable `ward_id`, validates or creates the FK to `ward_units(id)` with `ON DELETE SET NULL`, and validates or creates the supporting index.
2. `20261127103000_lock_nursing_lifecycle_table_writes.sql`: revokes all table privileges from PUBLIC, anon and authenticated for both nursing tables, then grants authenticated SELECT only.

The second migration is intentionally ordered after the ward-link schema repair. It does not replace the earlier ACL migrations; it closes the remaining explicit PUBLIC/anon table privilege surface while retaining authenticated RLS-governed reads.

## Application and RPC path

The inspected callers use RPCs rather than direct table mutation:
- Nursing handover UI calls `create_nursing_shift_handover` and `acknowledge_nursing_handover`.
- Clinical operations calls `create_nursing_care_plan`.
- The AI clinical-assist Edge Function reads handover context but does not write the handover table directly.

The later RPC hardening pins search paths and the handover creation function validates patient facility context and checks that an optional ward belongs to that facility.

## Test coverage

The repository already contains:
- `scripts/migration-20260912250000-acl-contract.mjs`, included in `npm run test:migration-parity`.
- `scripts/nursing-direct-write-lockdown-contract.mjs`, included in the main test chain.
- `supabase/tests/database/nursing_direct_write_access_contract.sql`, a 15-assertion pgTAP contract that checks RLS, authenticated read-only table access, anon denial, SECURITY DEFINER/search-path properties, authenticated/anon RPC execution, and the ward-link FK.

I strengthened the ACL source contract so it also checks that the pgTAP test retains its planned assertions and key privilege/FK assertions. The source contract has not been executed here; the pgTAP file has not been run against PostgreSQL.

## Disposition

- Preserve both `20260912250000` migration files; they are separate and cumulative.
- Do not renumber, delete, or replay either historical file until hosted-ledger identity and deployment provenance are established.
- Preserve the later ward-link-then-nursing-lockdown ordering.
- Clean-bootstrap and existing-install upgrade tests must assert identical effective table privileges, RLS, function EXECUTE privileges and schema constraints.
- No hosted database or migration ledger was changed in this review.
