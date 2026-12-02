# Hosted ledger body comparison — 16 duplicate-version candidates — 2026-12-02

## Scope and evidence

Compared the 16 same-normalized-name local migration candidates identified in the duplicate-version correlation report against the matching hosted-ledger `statements[]` bodies.

- Repository ref: `e5b7d77c11f2d64a5dbc2525a4a0d7022372ed69`
- Hosted ledger export: 417 records
- Ledger export SHA-256: `e59f041cd50da1256d42eee66096141e343dd7fc1bc17efa28b641adcd617a69`
- Candidate count: 16

## Result

| Classification | Count |
|---|---:|
| Strict normalized-body matches | 11 |
| Formatting-only token differences | 3 |
| Material token differences | 2 |
| Total candidates | 16 |

The strict result uses the repository's reviewed SQL normalizer. A second diagnostic token comparison distinguishes formatting-only differences from changes in the SQL token stream. The latter is a lexical diagnostic only, not a PostgreSQL parser or proof of semantic equivalence.

## Candidate-by-candidate results

| Local candidate | Hosted ledger version | Result |
|---|---:|---|
| `20260925200000_notification_advisor_finalization.sql` | `20260925163034` | Strict body match |
| `20260929100000_harden_ward_table_data_api_boundary.sql` | `20260929062847` | Strict body match |
| `20260929100000_insurance_company_master_data.sql` | `20260929063756` | Strict body match |
| `20260929103000_harden_operational_workspace_search_path.sql` | `20260929063050` | Strict body match |
| `20260929103000_service_catalogue_department_control.sql` | `20260929063454` | Strict body match |
| `20260929150000_canteen_dietary_operational_workspace.sql` | `20260929094721` | Formatting-only token match |
| `20260929150000_patient_canonical_insurer_linkage.sql` | `20260929081044` | Formatting-only token match |
| `20260929200000_fix_canteen_menu_rbac_realtime.sql` | `20260929143037` | Formatting-only token match |
| `20260929200000_role_dashboard_kpi_cleanup.sql` | `20260929141826` | Strict body match |
| `20260929203000_active_dashboard_role_context.sql` | `20260929142436` | Strict body match |
| `20260929203000_harden_security_definer_read_workspace_paths_batch6.sql` | `20260929143830` | Strict body match |
| `20260930012000_harden_department_queue_multirole.sql` | `20260930011120` | Material token difference |
| `20261002130000_pharmacy_global_catalogue_facility_stock_and_safety.sql` | `20261002131200` | Material token difference |
| `20261002130000_scope_appointment_workflows_to_active_facility.sql` | `20261002052916` | Strict body match |
| `20261002132500_patient_hub_read_rpc_get_compatibility.sql` | `20261002134652` | Strict body match |
| `20261002132500_pharmacy_global_category_edit.sql` | `20261002132256` | Strict body match |

## Material differences requiring separate provenance review

1. `20260930012000_harden_department_queue_multirole.sql` vs hosted `20260930011120`: local source sets the function `search_path` to an empty string; hosted source sets it to `pg_catalog, public`. This is a real function configuration difference, not whitespace.
2. `20261002130000_pharmacy_global_catalogue_facility_stock_and_safety.sql` vs hosted `20261002131200`: local source contains `DROP FUNCTION IF EXISTS` statements for pharmacy inventory RPC overloads that are absent from the hosted body. The token streams differ beyond formatting. The exact overload and dependency consequences require a separate signature/caller review.

## Formatting-only differences

The three candidates below differ under the strict normalizer but match under the additional lexical-token diagnostic:
- `20260929150000_canteen_dietary_operational_workspace.sql`
- `20260929150000_patient_canonical_insurer_linkage.sql`
- `20260929200000_fix_canteen_menu_rbac_realtime.sql`

These are classified as formatting-only for triage, not promoted to byte-for-byte or semantic identity.

## Disposition

- 11 candidates have normalized SQL body matches under the repository comparator.
- 3 additional candidates have matching diagnostic token streams but formatting differences.
- 2 candidates have material token differences and must remain unresolved.
- No local migration timestamp was changed; no migration was renamed, deleted, reordered, replayed, or applied.
- A matching SQL body under a different timestamp is evidence of source correlation, not proof that the local filename/version was the identity deployed in every environment.
- The 28 duplicate candidates without a same-name ledger record remain unclassified by this comparison.
- The 21 duplicate timestamp groups still block the migration identity preflight. No clean replay or production/hosted DDL is authorized by this report.
