# Hosted SQL ledger normalized-body comparison — batch 04

## Scope and method

This batch covers candidate files 85–96 of the 258-file candidate set (zero-based slice 84–96), compared with hosted ledger records sharing each candidate's exact version or normalized filename. The comparison removes SQL comments and collapses whitespace outside quoted tokens while preserving quoted strings, identifiers, and dollar-quoted bodies. It measures normalized textual equality, not PostgreSQL semantic equivalence.

## Batch result

| Measure | Result |
|---|---:|
| Candidate files compared | 12 |
| Candidate-to-ledger comparisons | 12 |
| Normalized SQL body matches | 2 |
| Normalized SQL body mismatches | 10 |

## Comparison register

| Repository candidate | Hosted ledger version | Result |
|---|---|---|
| `20260928220815_harden_triage_priority_authority.sql` | `20260928220815` | Mismatch |
| `20260928224825_harden_triage_table_data_api_boundary.sql` | `20260928224825` | Match |
| `20260928233000_triage_offline_idempotency.sql` | `20260928234353` | Mismatch |
| `20260928234414_harden_triage_offline_execute_boundary.sql` | `20260928234414` | Mismatch |
| `20260929060000_triage_server_vital_requirement_parity.sql` | `20260929055007` | Match |
| `20260929062000_triage_offline_replay_race_safety.sql` | `20260929055513` | Mismatch |
| `20260929070000_ward_bed_facility_boundary.sql` | `20260929055841` | Mismatch |
| `20260929073000_inpatient_facility_boundaries.sql` | `20260929061302` | Mismatch |
| `20260929080000_ward_bed_management_control_plane.sql` | `20260929062036` | Mismatch |
| `20260929081500_ward_management_facility_selection.sql` | `20260929062038` | Mismatch |
| `20260929083000_ward_management_workspace_read_surface.sql` | `20260929062043` | Mismatch |
| `20260929084500_expand_department_service_creation_roles.sql` | `20260929062045` | Mismatch |

## Engineering interpretation

This batch is concentrated in triage and inpatient facility/ward management. Ten source pairs differ textually, including multiple candidates whose repository timestamps differ from the hosted ledger timestamps. Those are high-priority provenance cases because they touch clinical priority authority, offline replay safety, facility boundaries, and inpatient bed/ward workflows.

The matches confirm only that the normalized source text is identical under the stated normalizer. They do not prove when or in what order the migration was applied. Mismatches do not by themselves prove a functional defect or deployed schema divergence.

## Disposition

Retain all repository files and hosted records. Do not rename, delete, reorder, or combine migrations based on this comparison. Resolve each mismatch using commit history, deployment records, and a trusted live schema/catalog snapshot, followed by clean-install and upgrade replay.

No migration source or hosted ledger row was modified. No SQL was applied, and no hosted database was changed. The aggregate for the first 60 candidate files remains provisional until its earlier mismatch-register/count inconsistency is audited.
