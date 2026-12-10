# Hosted migration ledger body comparison — tranche 20 (2026-12-10)

## Scope and method

- Source commit: `05c6cd03443bf67e8fbf6f7c3d0df06f555cb608`
- Candidate file slice: 191–200
- Local files / hosted rows / pairings: 10 / 10 / 10
- Normalized matches: 8
- Normalized differences: 2
- Fetch / normalization errors: 0 / 0

## Pair results

| Hosted version | Hosted ledger name | Local candidate | Result |
|---|---|---|---|
| `20261002115106` | `scope_patient_hub_to_active_facility` | `20261002115106_scope_patient_hub_to_active_facility.sql` | Match |
| `20261002131200` | `pharmacy_global_catalogue_facility_stock_and_safety` | `20261002130000_pharmacy_global_catalogue_facility_stock_and_safety.sql` | Difference |
| `20261002052916` | `scope_appointment_workflows_to_active_facility` | `20261002130000_scope_appointment_workflows_to_active_facility.sql` | Match |
| `20261002131449` | `pharmacy_legacy_stock_reconciliation_rpc` | `20261002132000_pharmacy_legacy_stock_reconciliation_rpc.sql` | Match |
| `20261002134652` | `patient_hub_read_rpc_get_compatibility` | `20261002132500_patient_hub_read_rpc_get_compatibility.sql` | Match |
| `20261002132256` | `pharmacy_global_category_edit` | `20261002132500_pharmacy_global_category_edit.sql` | Match |
| `20261002054934` | `patient_hub_and_test_facility_context_repair` | `20261002160000_patient_hub_and_test_facility_context_repair.sql` | Match |
| `20261002134656` | `reassert_start_appointment_encounter_facility_context` | `20261002180000_reassert_start_appointment_encounter_facility_context.sql` | Difference |
| `20261003094123` | `harden_service_order_and_invoice_facility_boundaries` | `20261003101500_harden_service_order_and_invoice_facility_boundaries.sql` | Match |
| `20261003094747` | `harden_billing_workflow_facility_boundaries` | `20261003104000_harden_billing_workflow_facility_boundaries.sql` | Match |

## Triage

The two differences are:
- Pharmacy global catalogue, facility stock and safety: normalized local body 41,943 characters versus hosted 39,474. This is a substantial divergence in a medication/inventory-sensitive migration; review the exact changed statements, dependent functions/triggers, constraints, RLS and grants before proposing any forward-only correction.
- Reassert start-appointment/encounter facility context: normalized local body 5,438 versus hosted 5,072. Review the precise facility-derivation and authorization predicates.

The remaining eight comparisons match under the stated normalizer, including patient-hub active-facility scope, appointment workflow facility scope, pharmacy legacy stock reconciliation, patient-hub RPC compatibility, category editing, patient/test facility-context repair, service-order/invoice facility boundaries, and billing workflow facility boundaries.

## Interpretation and disposition

Normalized equality is a textual signal only, not semantic equivalence or proof of deployment provenance. Evidence-only: no historical migration source or hosted schema/ledger was changed; no migration was applied, reset, or replayed.
