# Hosted migration ledger body comparison — tranche 24 (2026-12-10)

## Scope and result

- Repository / branch: `kingpumpski/harmony-health-hub` / `chore/forward-only-migration-governance`
- Source commit: `c3f7789f5d4dd3a5f2893ccb7a3f18121afd49d2`
- Candidate file slice: 231–240
- Candidate files fetched: 10
- Hosted ledger records compared: 10
- Pairings: 10
- Normalized matches: 3
- Normalized differences: 7
- Fetch errors: 0
- Normalization errors: 0

## Pair-level results

| Hosted version | Ledger name | Local candidate | Result | Local / hosted normalized chars |
|---|---|---|---|---:|
| `20261004215532` | `align_platform_facility_compatibility_wrapper` | `20261004265500_align_platform_facility_compatibility_wrapper.sql` | Difference | 809 / 785 |
| `20261004224404` | `complete_platform_user_facility_membership_workflows` | `20261004273000_complete_platform_user_facility_membership_workflows.sql` | Difference | 5,329 / 5,697 |
| `20261004225608` | `complete_platform_user_role_assignment_workflow` | `20261004275000_complete_platform_user_role_assignment_workflow.sql` | Match | 2,612 / 2,612 |
| `20261004231700` | `harden_bilateral_facility_data_sharing` | `20261004280000_harden_bilateral_facility_data_sharing.sql` | Difference | 7,439 / 7,255 |
| `20261005094757` | `align_operational_workspace_admin_roles` | `20261005090500_align_operational_workspace_admin_roles.sql` | Difference | 1,415 / 1,511 |
| `20261005091332` | `cleanup_inactive_user_facility_context` | `20261005091500_cleanup_inactive_user_facility_context.sql` | Difference | 3,369 / 3,470 |
| `20261005101014` | `reconcile_workspace_and_pharmacy_rpc_compatibility` | `20261005110000_reconcile_workspace_and_pharmacy_rpc_compatibility.sql` | Difference | 1,987 / 1,971 |
| `20261005100356` | `reconcile_workspace_role_resolution_and_zero_stock_edit` | `20261005110100_reconcile_workspace_role_resolution_and_zero_stock_edit.sql` | Difference | 5,921 / 6,212 |
| `20261005101247` | `reconcile_inpatient_workspace_facility_boundaries` | `20261005110200_reconcile_inpatient_workspace_facility_boundaries.sql` | Match | 10,391 / 10,391 |
| `20261005101316` | `remove_ambiguous_pharmacy_inventory_overloads` | `20261005110300_remove_ambiguous_pharmacy_inventory_overloads.sql` | Match | 317 / 317 |

## Difference triage

The seven differences cluster around:
- Platform facility compatibility wrapper and superuser authorization.
- Platform user facility-membership workflows.
- Bilateral facility data-sharing agreement creation and enforcement.
- Operational workspace admin-role compatibility and dynamic function replacement.
- Cleanup of inactive user/facility context.
- Pharmacy inventory RPC signature/compatibility and zero-stock editing.

The first divergence in each differing source was inspected. The observed differences begin as whitespace/layout changes within function or dynamic-SQL bodies. Because the normalizer preserves dollar-quoted body text, these remain reported as differences. No complete token-level equivalence or semantic equivalence is claimed. The dynamic replacement and facility-sharing workflows are particularly sensitive and require explicit review of role precedence, facility boundaries, scope enforcement, and function signatures before any corrective action.

## Method and interpretation

Quote-preserving SQL normalization: normalize line endings; remove line and nested block comments; collapse whitespace outside quoted tokens; fold ASCII case only outside quoted tokens; preserve quoted identifiers, string literals, escape strings and dollar-quoted bodies; join hosted statement arrays with semicolon/newline separators.

A normalized match means textual equality under this normalizer only. It does not prove PostgreSQL semantic equivalence, exact historical provenance, or that a local file was the artifact originally applied to the hosted database. A difference is a review flag, not authorization to edit or reorder a historical migration.

## Disposition

Evidence-only. No historical migration was changed. No hosted DDL, migration apply, reset, ledger repair, Auth/Storage change, extension install, or replay was performed.
