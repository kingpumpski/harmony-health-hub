# Hosted migration ledger body comparison — tranche 26 (2026-12-10)

## Scope
- Governance branch: `chore/forward-only-migration-governance`
- Source commit: `6175db66910458c047b7ef6d3462480429be00ae`
- Candidate file slice: 251–258 (9 remaining candidate files / pairings)
- Hosted ledger records compared: 9
- Normalized SQL matches: 9
- Normalized SQL differences: 0
- Fetch errors: 0
- Normalization errors: 0

## Results

| Hosted version | Ledger name | Local migration | Result |
|---|---|---|---|
| `20261013161651` | `index_lab_specimen_foreign_keys` | `20261013161651_index_lab_specimen_foreign_keys.sql` | Match |
| `20261013161739` | `harden_atomic_inpatient_bed_transfer_facility_boundary` | `20261013161739_harden_atomic_inpatient_bed_transfer_facility_boundary.sql` | Match |
| `20261013161848` | `add_specialist_app_roles` | `20261013161848_add_specialist_app_roles.sql` | Match |
| `20261013161853` | `specialist_clinical_workflows_schema` | `20261013161853_specialist_clinical_workflows_schema.sql` | Match |
| `20261013161858` | `reconcile_specialist_clinical_staff_helper` | `20261013161858_reconcile_specialist_clinical_staff_helper.sql` | Match |
| `20261014102159` | `harden_lab_approval_patient_facility_lineage` | `20261014102159_harden_lab_approval_patient_facility_lineage.sql` | Match |
| `20261014102730` | `restore_platform_facility_directory_rpc` | `20261014102730_restore_platform_facility_directory_rpc.sql` | Match |
| `20261014103413` | `lab_specimens_explicit_deny_policy` | `20261014103413_lab_specimens_explicit_deny_policy.sql` | Match |
| `20261014104232` | `index_specialist_workflow_foreign_keys` | `20261014104232_index_specialist_workflow_foreign_keys.sql` | Match |

## Engineering interpretation

All nine final pairings match after quote-preserving SQL normalization. The slice covers:
- laboratory specimen foreign-key indexes;
- inpatient bed-transfer facility-boundary hardening;
- specialist application roles and clinical workflow schema;
- specialist clinical staff helper reconciliation;
- laboratory approval patient/facility lineage;
- platform facility-directory RPC restoration;
- explicit-deny policy for laboratory specimens; and
- specialist workflow foreign-key indexes.

These results close the repository candidate-to-ledger comparison inventory (258 candidate files / 261 pairings). They do not establish byte-for-byte provenance of the original applied source, semantic equivalence under PostgreSQL, or successful clean bootstrap/replay. Differences recorded in earlier tranches remain subject to exact source triage.

## Comparison method

Normalize CRLF/CR line endings; remove line and nested block comments; collapse whitespace outside quoted tokens; fold ASCII case only outside quoted tokens; preserve quoted identifiers, string literals, escape strings and dollar-quoted bodies; join hosted statement arrays with semicolon/newline separators. A normalized match is textual equality under this normalizer only.

## Safety / disposition

Evidence-only. No historical migration SQL was changed. No hosted DDL, migration apply, reset, ledger repair, Auth/Storage setting change, extension install, or replay was performed. PR #444 remains draft and not merge-ready.
