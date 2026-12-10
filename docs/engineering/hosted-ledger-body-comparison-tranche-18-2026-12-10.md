# Hosted migration ledger body comparison — tranche 18 (2026-12-10)

## Scope and method

- Branch: `chore/forward-only-migration-governance`
- Source commit: `8f84285e28d775772880949efce7448a266c331a`
- Candidate file slice: 171–180
- Hosted rows / local files / pairings: 10 / 10 / 10
- Normalized matches: 3
- Normalized differences: 7
- Fetch errors: 0
- Normalization errors: 0

Normalization preserves quoted identifiers, string literals, escape strings and dollar-quoted bodies while removing comments, normalizing line endings and whitespace, and folding ASCII case only outside quoted tokens.

## Pair results

| Hosted version | Hosted ledger name | Local candidate | Result |
|---|---|---|---|
| `20261001152610` | `20261001160000_harden_pharmacy_pos_facility_context` | `20261001152610_harden_pharmacy_pos_facility_context.sql` | Difference |
| `20261001152635` | `clinician_report_only_access` | `20261001152635_clinician_report_only_access.sql` | Match |
| `20261001152820` | `remove_practitioner_pharmacy_permission` | `20261001152820_remove_practitioner_pharmacy_permission.sql` | Match |
| `20261001152932` | `20261001101500_harden_authenticated_clinical_mutation_boundaries` | `20261001152932_harden_authenticated_clinical_mutation_boundaries.sql` | Difference |
| `20261001161505` | `patient_hub_profile_access` | `20261001161505_patient_hub_profile_access.sql` | Difference |
| `20261001162112` | `repair_appointment_worklist_and_notification_provider_rpc` | `20261001162112_repair_appointment_worklist_and_notification_provider_rpc.sql` | Difference |
| `20261001213448` | `refresh_postgrest_patient_history_rpc_schema_cache` | `20261001163500_refresh_postgrest_patient_history_rpc_schema_cache.sql` | Match |
| `20261001165327` | `super_admin_test_mode_toggle` | `20261001180000_super_admin_test_mode_toggle.sql` | Difference |
| `20261001200302` | `platform_superuser_facility_onboarding` | `20261001200000_platform_superuser_facility_onboarding.sql` | Difference |
| `20261001204413` | `fix_workflow_notification_role_enum_cast` | `20261001210000_fix_workflow_notification_role_enum_cast.sql` | Difference |

## Engineering triage

The seven differences touch pharmacy point-of-sale facility context, authenticated clinical mutation boundaries, patient-hub profile access, appointment worklists/notification-provider RPCs, super-admin test-mode controls, platform-superuser facility onboarding, and workflow notification role-enum casting. Prioritize exact source review of facility boundaries, mutation authorization, and privileged test-mode/onboarding controls.

The three matches are `clinician_report_only_access`, `remove_practitioner_pharmacy_permission`, and `refresh_postgrest_patient_history_rpc_schema_cache`.

Some hosted ledger names contain timestamp-like prefixes that differ from the local migration filename. Pairing is based on the established version/name correlation rules and does not prove exact historical source identity.

## Interpretation and disposition

A normalized match is textual equality under this normalizer only. It does not establish PostgreSQL semantic equivalence or deployment provenance. Differences require source-level review against the exact hosted statement arrays and immutable source history before any forward-only correction is proposed.

Evidence-only tranche: no historical migration source was changed; no hosted DDL, migration application, ledger repair, reset, Auth/Storage setting change, extension installation, or replay was performed.
