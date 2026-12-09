# Ward and inpatient migration body-difference triage — 2026-12-09

## Scope

Supplemental source-level review of the seven normalized body differences recorded in hosted-ledger comparison tranche 10. The original comparison remains conservative: it preserves whitespace inside dollar-quoted function bodies and therefore flags formatting changes rather than guessing at semantic equivalence.

## Secondary lexical review

A separate token-stream comparison preserved quoted identifiers and string literals, removed comments, normalized SQL/PLpgSQL token spacing and case-folded unquoted identifiers. This is a diagnostic layer only; it is not a PostgreSQL parser, AST comparison or semantic-equivalence proof.

| Candidate | Hosted version | Secondary disposition |
|---|---|---|
| `20260929070000_ward_bed_facility_boundary.sql` | `20260929055841` | Token streams match; conservative difference is formatting-only |
| `20260929073000_inpatient_facility_boundaries.sql` | `20260929061302` | Token streams match; conservative difference is formatting-only |
| `20260929080000_ward_bed_management_control_plane.sql` | `20260929062036` | Token streams match; conservative difference is formatting-only |
| `20260929081500_ward_management_facility_selection.sql` | `20260929062038` | Token streams match; conservative difference is formatting-only |
| `20260929083000_ward_management_workspace_read_surface.sql` | `20260929062043` | Only redundant output-column aliases on the second SELECT of a UNION differ; first SELECT defines UNION output names. Likely semantics-neutral, but not parser-verified |
| `20260929084500_expand_department_service_creation_roles.sql` | `20260929062045` | Token streams match; conservative difference is formatting-only |
| `20260929090000_harden_legacy_ward_visibility.sql` | `20260929062248` | Behavioral difference: local candidate restricts unmatched legacy-ward rows to admin/it_admin; hosted body also allows any role with a non-null facility context |

The seven differences therefore break down into five formatting-only token matches, one redundant-alias difference, and one genuine authorization-condition difference. The original normalized status is unchanged.

## Live final-state verification

Read-only catalog inspection shows the currently deployed `public.get_ward_management_workspace(integer)` has since been reconciled by the later source migration `20261005110200_reconcile_inpatient_workspace_facility_boundaries.sql`:

- SECURITY DEFINER with empty `search_path`.
- Authenticated EXECUTE; anon EXECUTE denied.
- Role resolution includes system_superuser, admin, it_admin, practitioner, nurse, midwife and specialist_nurse.
- A selected active facility is required for every role except system_superuser.
- Unmatched legacy `wards` are visible only to admin, it_admin and system_superuser.
- Facility-scoped ward and bed records are filtered to the selected facility, with a platform-level bypass only for system_superuser.

The live `create_ward_unit(text,text,text,text,uuid)` is SECURITY DEFINER with a fixed `pg_catalog, public` search_path, requires authentication and admin/it_admin role, validates an active facility, and checks facility access. Its four-argument wrapper uses the current user's facility, has an empty search_path, and denies anon execution.

The live `transfer_patient_ward_bed_workflow(uuid,uuid,uuid,uuid,text,text)` has an empty search_path and authenticated-only execution. Its current definition checks patient/admission lineage, destination and source facility access, and rejects cross-facility movement.

## Disposition

The old candidate/hosted body mismatch for legacy ward visibility is not a reason to overwrite either historical source. The later, live function is stricter and is represented by the later repository reconciliation migration. Preserve the historical artifacts and retain the later reconciliation in the dependency graph.

The remaining source task is to keep the live final-state contract and the later migration contract aligned, then validate the full chain in isolated PostgreSQL replay after the duplicate-version and canonical-baseline blockers are resolved.

No hosted schema, function, ACL or data was changed.
