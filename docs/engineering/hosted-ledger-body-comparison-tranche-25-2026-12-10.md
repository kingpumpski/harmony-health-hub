# Hosted migration ledger body comparison — tranche 25 (2026-12-10)

## Scope and result

- Repository / branch: `kingpumpski/harmony-health-hub` / `chore/forward-only-migration-governance`
- Source commit: `e67fd8a46b2af3544a4860760fd93e98e16f157b`
- Candidate file slice: 241–250
- Candidate files fetched: 10
- Hosted ledger records compared: 10
- Pairings: 10
- Normalized matches: 5
- Normalized differences: 5
- Fetch errors: 0
- Normalization errors: 0

## Pair-level results

| Hosted version | Ledger name | Local candidate | Result | Local / hosted normalized chars |
|---|---|---|---|---:|
| `20261005102108` | `harden_patient_workflow_admin_roles` | `20261005110400_harden_patient_workflow_admin_roles.sql` | Difference | 5,988 / 6,003 |
| `20261005102543` | `harden_missing_foreign_key_indexes` | `20261005110500_harden_missing_foreign_key_indexes.sql` | Match | 421 / 421 |
| `20261005120028` | `unify_runtime_patient_directory_and_pharmacy_zero_price_edits` | `20261005123000_unify_runtime_patient_directory_and_pharmacy_zero_price_edits.sql` | Difference | 11,838 / 7,586 |
| `20261005120259` | `allow_zero_price_pharmacy_creation` | `20261005123500_allow_zero_price_pharmacy_creation.sql` | Match | 4,021 / 4,021 |
| `20261006095729` | `patient_portal_self_service_runtime_reconciliation` | `20261006095000_patient_portal_self_service_runtime_reconciliation.sql` | Difference | 8,248 / 8,070 |
| `20261006144457` | `reconcile_platform_admin_workspace_context` | `20261006113000_reconcile_platform_admin_workspace_context.sql` | Match | 15,280 / 15,280 |
| `20261006144500` | `revoke_anon_review_queue_security_definers` | `20261006120000_revoke_anon_review_queue_security_definers.sql` | Difference | 376 / 360 |
| `20261006152312` | `reconcile_remaining_facility_review_schema` | `20261006153000_reconcile_remaining_facility_review_schema.sql` | Difference | 3,566 / 3,581 |
| `20261007151221` | `patient_portal_identity_index` | `20261007161000_patient_portal_identity_index.sql` | Match | 280 / 280 |
| `20261008163616` | `patient_telemedicine_availability_reconciliation` | `20261008170000_patient_telemedicine_availability_reconciliation.sql` | Match | 2,643 / 2,643 |

## Priority difference triage

1. **`20261005120028` — patient directory and pharmacy runtime reconciliation.** The local candidate begins with `create_pharmacy_inventory_item`, whereas the hosted body begins by dropping/recreating `get_patient_directory`. The 4,252-character delta is substantial and is not a whitespace variation. Treat this as a likely source/identity mismatch until provenance proves otherwise. Do not merge the two bodies or reassign the ledger identity.
2. **`20261006095729` — patient portal self-service.** The patient lookup condition differs in predicate grouping and may change the effective combination of identity and patient-status filters. This is a patient privacy/ownership boundary. Review the full WHERE clause and explicit parentheses before any conclusion.
3. **`20261006144500` — review queue SECURITY DEFINER execution boundary.** Local source revokes EXECUTE from both PUBLIC and anon; hosted source revokes only from anon before granting authenticated. This is a direct ACL difference. Verify the exact historical source and current ACLs; do not assume the authenticated grant cancels PUBLIC exposure.
4. **`20261005102108` — patient workflow admin roles.** The hosted function declares an additional `v_role text` variable absent from local source. Review the complete patient-update authorization function.
5. **`20261006152312` — facility review schema.** Initial divergence is whitespace/layout in the UNION ALL facility review inventory query. Keep unresolved until complete query comparison.

## Method and interpretation

Quote-preserving SQL normalization: normalize line endings; remove line and nested block comments; collapse whitespace outside quoted tokens; fold ASCII case only outside quoted tokens; preserve quoted identifiers, string literals, escape strings and dollar-quoted bodies; join hosted statement arrays with semicolon/newline separators.

A normalized match means textual equality under this normalizer only. It does not prove PostgreSQL semantic equivalence, exact historical provenance, or that a local file was the artifact originally applied to the hosted database. A difference is a review flag, not authorization to edit or reorder a historical migration.

## Disposition

Evidence-only. No historical migration was changed. No hosted DDL, migration apply, reset, ledger repair, Auth/Storage change, extension install, or replay was performed.
