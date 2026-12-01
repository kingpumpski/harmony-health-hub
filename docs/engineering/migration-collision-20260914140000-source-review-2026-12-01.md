# Migration collision source review: 20260914140000

Reviewed on 2026-12-01 against the governance branch and later clinical workflow repairs. Source review only; no hosted migration identity or live catalog state is inferred.

## Colliding sources

- `20260914140000_clinical_direct_mutation_surface_hardening.sql`
- `20260914140000_theatre_emergency_transfusion_lifecycle_hardening.sql`

The sources are complementary and affect separate mutation boundaries. Preserve both historical files. No same-object DDL replacement conflict was found.

## Direct clinical mutation surface

The first migration revokes authenticated direct DML on lab orders/results, imaging orders, prescriptions and pharmacy inventory. It creates a pharmacy inventory RPC and reasserts execution on payment-gated lab/imaging and prescription RPCs.

Important qualifications:
- The initial `create_pharmacy_inventory_item` function is SECURITY DEFINER with `search_path=public`, and its original insert does not assign a facility_id. Later pharmacy migrations replace/reconcile the inventory create/update path with explicit active-facility attribution and facility-owned stock semantics.
- The direct-DML revokes must be evaluated with the final RPC set and table grants. Later privilege migrations may add read access but should not reopen direct clinical writes.
- Validate that all UI write paths use approved RPCs and that no required workflow was left without a permitted mutation route.

## Theatre, emergency and transfusion lifecycle

The second migration adds encounter links, creates/updates theatre, emergency and transfusion lifecycle RPCs, and revokes direct authenticated DML on those tables. It restricts RPC execution to authenticated users and encodes state transitions/consent and encounter checks.

Later source evolution adds important safeguards:
- `20260920083000_theatre_transfusion_lifecycle_consistency_hardening.sql` tightens theatre state transitions, cancellation reasons and transfusion verification before administration.
- `20260923143000_emergency_theatre_transfusion_patient_context.sql` improves patient/encounter checks for create workflows.
- `20261004234000_harden_fertility_maternity_transfusion_theatre_workflows.sql` pins search paths and hardens selected maternity/transfusion/theatre workflows.
- `20261004255500_correct_transfusion_event_facility_context.sql` replaces the transfusion event RPC with patient/facility-context checks, facility attribution and audit.
- `20261004260500_correct_theatre_transition_facility_context.sql` replaces the theatre transition RPC with patient/facility-context checks, facility attribution and audit.

Follow-up source review (2026-12-01) resolved the first three source-level questions:
- `20261001095700_harden_acute_clinical_facility_lineage.sql` installs `enforce_clinical_facility_lineage()` on emergency_cases, theatre_cases and transfusion_records. The trigger rejects missing patient attribution, derives facility_id from the patient when absent, rejects mismatched facility IDs, and requires the active facility for non-admin/non-IT-admin callers.
- `20261004184500_harden_clinical_creation_facility_context.sql` replaces `create_emergency_case` with an empty search_path, `assert_patient_facility_context`, explicit facility_id insertion and authenticated-only EXECUTE.
- `20261004223000_harden_direct_clinical_documentation_facility_context.sql` replaces `create_theatre_case` and `create_transfusion_record`; both assert patient facility context, persist facility_id and use an empty search_path with PUBLIC/anon revoked and authenticated EXECUTE granted.
- `20261003120000_harden_patient_emergency_imaging_facility_context.sql` replaces `transition_emergency_case` with patient facility assertion and case/patient facility equality checks, plus empty search_path and authenticated-only EXECUTE.
- The later theatre transition and transfusion event corrections (`20261004260500` and `20261004255500`) enforce patient/facility lineage, persist missing facility attribution and pin search_path/ACL.

No additional source-level forward repair is justified for these six create/transition entrypoints based on the reviewed chain. Remaining gates are final hosted catalog/ACL/RLS verification, test-mode behavior across privileged roles, trigger/function replay against the unresolved clinical schema collision, and disposable clean-install/upgrade tests. Do not infer runtime correctness from source inspection alone.

Theatre/transfusion lifecycle RPCs are clinical operations; regression tests should prove valid state transitions and authorization boundaries without weakening consent, identity, independent verification or audit requirements.

## Disposition

`ordered_partial_order_review`: retain both migrations and their later ordered repairs. The shared timestamp remains unresolved for hosted identity/provenance. Targeted follow-up is required for create/transition facility boundaries and final ACL/catalog state. No hosted Supabase change or database test is claimed.
