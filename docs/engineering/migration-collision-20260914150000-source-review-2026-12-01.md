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
- The final source chain replaces `create_admission_workflow` in `20261001102129_harden_admission_and_imaging_facility_context.sql`: it requires a patient facility, checks active-facility alignment (with the intended admin/IT-admin exception), validates that the selected ward and bed belong to that same facility, and persists `admissions.facility_id`. `20261004193000` pins its search_path empty, and `20261005153000` exposes a role-checked authenticated wrapper. These are source-level findings; verify the final deployed catalog and wrapper ACLs.
- A separate legacy RPC, `transfer_patient_ward_bed_workflow`, remains granted to authenticated users. Its original facility logic checks access to destination/source beds and prevents source-to-destination cross-facility movement, but it does not require the admission facility and patient facility to match the destination facility when there is no source bed (initial placement). The newer Ward Bed Board RPC `transfer_inpatient_bed` does enforce admission, patient, target and ward facility equality, but does not remove the older callable path.
- A forward-only repair at `20261201150000_enforce_patient_facility_on_legacy_bed_movement.sql` now adds fail-closed checks that admission and patient facility match, destination bed matches the admission facility, and any source bed matches both. It preserves the older RPC for trusted SECURITY DEFINER wrappers and reasserts its empty search_path and ACLs. A source contract is wired into `test:inpatient-bed-transfer-facility`.
- Confirm every frontend mutation path uses an intended admission/bed RPC and no locked table write remains in active UI code.
- Verify final effective DML grants, function ACLs, RLS, search_path, facility lineage, and idempotent/concurrent bed transitions. Execute both new forward-repair source contracts and replay the SQL in disposable PostgreSQL; neither has been run as part of this source review.

## Claims and nursing boundary

The second source revokes authenticated direct INSERT on nursing care plans and ward units, and direct INSERT/UPDATE/DELETE on insurance claims. These are cumulative restrictions, not competing schema changes.

Verify later nursing privilege lockdowns preserve intended SELECT and audited RPC writes. Verify insurance-claim UI and service paths use approved claim lifecycle RPCs and that later facility/role checks remain intact.

## Disposition

`ordered_partial_order_review`: preserve both sources. The migration identity remains unresolved against hosted ledger provenance. Validate final grants/RPCs and clean-bootstrap plus existing-install upgrade replay before authorizing application. No hosted database change or database test is claimed.