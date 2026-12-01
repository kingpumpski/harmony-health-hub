# Transfusion same-facility witness authorization repair — 2026-12-01

## Finding

The prior `verify_transfusion_record(uuid, uuid)` checked the caller's clinical role, rejected self-witnessing, and required an issued record, consent and a unit identifier. It did not prove that the witness had an active membership at the patient's facility. The existing appointment clinician directory was not suitable as a witness source: its current facility-scoped implementation returns practitioner/radiologist roles only, while the transfusion witness policy permits a wider clinical role set.

## Forward-only repair staged

Added `supabase/migrations/20261201090000_enforce_same_facility_transfusion_witness.sql`:

- Replaces the verification RPC with a pinned empty `search_path`.
- Requires the verifier to have an active membership at the patient's facility.
- Requires the independent witness to have an allowed clinical role and an active membership at that same facility.
- Requires the transfusion record and patient facility attribution to agree; unresolved or mismatched attribution fails closed.
- Rejects self-witnessing and prevents an existing witness attestation from being overwritten.
- Replaces the integrity trigger so the witness's same-facility active membership and independence from `administered_by` are rechecked when the record enters or remains in the active administration lifecycle.
- Revokes direct client execution on the internal trigger function.
- Adds `get_transfusion_verification_context(uuid)`, a facility-scoped SECURITY DEFINER RPC that returns verification state and only eligible same-facility witness choices. It is not executable by anon or PUBLIC.

## UI and regression coverage

`src/pages/TransfusionBoard.tsx` now loads the protected verification context for issued records, offers eligible independent witnesses, records verification through the server RPC, and only offers the `running` transition after the returned verification state confirms compatibility and a witness. It continues to use the operational workspace for the worklist and does not query `transfusion_records` directly.

Added `supabase/tests/database/transfusion_same_facility_witness_contract.sql` with 11 pgTAP assertions for function security mode, search paths, ACLs, active facility membership, witness role/independence, and context RPC restrictions. The source contract is wired into both the main test suite and migration-parity CI. The migration-contract workflow path filters now include the transfusion page and its source contract.

## Verification status

On the current PR head, the migration-parity regression stage passed, including:
- the hosted-ledger source reconciliation snapshot contract;
- the transfusion UI/backend source contract;
- the existing collision, ACL and forward-only source contracts.

The migration contract still fails closed at the separate migration identity preflight because 21 historical duplicate-version groups remain. PostgreSQL startup, clean replay and the new 11-assertion database contract have therefore **not** run. The Quality workflow is still running at the time of this note; no final Quality result is claimed here.

No hosted Supabase migration was applied, no production DDL/DML was executed, and PR #444 remains draft and unmerged. The new migration is staged for review and disposable-database validation only; it is not a clinical validation or authorization to use the feature in production.
