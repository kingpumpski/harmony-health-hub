# Migration collision source review: 20260914150000

Reviewed against governance-branch source and later inpatient workflow migrations. Source review only; hosted execution provenance and live catalog state are not established.

## Sources

- `20260914150000_admission_bed_direct_mutation_reconciliation.sql`
- `20260914150000_clinical_claim_nursing_direct_mutation_hardening.sql`

These migrations cover separate mutation surfaces and should both be preserved.

## Admission, encounter and bed boundary

The first source revokes authenticated INSERT/UPDATE/DELETE on encounters, legacy beds, ward_beds and admissions, while retaining authenticated execution of `create_encounter_workflow`. It explicitly leaves admission/bed tables locked until lifecycle RPC coverage exists.

Later source migrations add admission creation/discharge and encounter admission workflows, then harden replay consistency, bed assignment/release, transfer, cleaning and ward/bed configuration. The later transfer workflow uses row/advisory locks, checks active admission and target bed availability, and records a care transition/audit event. Later ward/bed control-plane RPCs restrict structural configuration to Admin/IT Admin and require facility context.

Important validation:
- The early `create_admission_workflow` and `discharge_admission_workflow` definitions use SECURITY DEFINER with `search_path=public`; later replacements and hardening must be verified from the final catalog.
- The original admission creation path checks role and patient existence but does not visibly enforce patient/actor facility alignment. Later encounter-based admission workflows and facility-context repairs are separate paths; do not infer they replace every legacy caller.
- Confirm every frontend mutation path uses an intended admission/bed RPC and no locked table write remains in active UI code.
- Verify final effective DML grants, function ACLs, RLS, search_path, facility lineage, and idempotent/concurrent bed transitions.

## Claims and nursing boundary

The second source revokes authenticated direct INSERT on nursing care plans and ward units, and direct INSERT/UPDATE/DELETE on insurance claims. These are cumulative restrictions, not competing schema changes.

Verify later nursing privilege lockdowns preserve intended SELECT and audited RPC writes. Verify insurance-claim UI and service paths use approved claim lifecycle RPCs and that later facility/role checks remain intact.

## Disposition

`ordered_partial_order_review`: preserve both sources. The migration identity remains unresolved against hosted ledger provenance. Validate final grants/RPCs and clean-bootstrap plus existing-install upgrade replay before authorizing application. No hosted database change or database test is claimed.