# Duplicate migration source review: 20260929150000 — canteen, operational workspace and insurer linkage

## Scope and disposition

Three independent SQL files share version `20260929150000`:

1. `20260929150000_canteen_dietary_operational_workspace.sql`
2. `20260929150000_operational_workspace_scope_hardening.sql`
3. `20260929150000_patient_canonical_insurer_linkage.sql`

They create different objects and do not define competing versions of the same function or table. Preserve all three feature scopes. Their shared timestamp remains a migration-identity/provenance blocker; do not arbitrarily rename, delete or replay them until the hosted ledger and deployment provenance are reconciled.

## Canteen dietary workspace

The original migration creates meal menus/items, an authenticated canteen menu-save RPC, a privileged active-patient-order reader, realtime refresh triggers and a private canteen broadcast policy. The following chronological corrections were traced:

- `20260929151500_fix_canteen_realtime_topic_authorization.sql` corrects the realtime topic authorization after the initial migration.
- `20260929152000_restrict_canteen_patient_context_fields.sql` removes the free-text meal-notes output but retains chronic conditions and active diagnosis data.
- `20261127101000_fix_canteen_patient_order_facility_scope.sql` adds active-facility filtering for meal orders, patients, linked meal plans and diagnosis/encounter lineage. Only `system_superuser` bypasses facility selection.
- `20261004241000_harden_operational_workspace_read_boundaries.sql` pins the reader's empty search path and authenticated-only EXECUTE boundary.

The facility repair did not minimize the returned clinical data: the reader still exposed chronic conditions and diagnosis/ICD information to the canteen role. The UI displayed those fields. Canteen operations need the meal order and documented dietary-plan restrictions; broad diagnoses and chronic-condition history are not necessary fields for this operational queue.

### Forward-only correction added

Added `20261201130000_minimize_canteen_patient_order_context.sql`:
- Replaces the RPC with a meal-service-only result: patient/order identity, meal type/time/status, plan type and dietary restrictions.
- Requires matched non-null facility lineage between the meal order and patient for every caller.
- Requires a linked meal plan to belong to the same patient and facility.
- Requires a selected active facility for ordinary facility admins/canteen users; only `system_superuser` can read across facilities.
- Keeps empty search_path and authenticated-only EXECUTE.
- Excludes diagnoses, chronic conditions and free-text meal notes from the result.

The Canteen Meals UI now displays only the meal-service fields. Historical migrations remain unchanged.

Added a source contract and an eight-assertion pgTAP contract. The migration-parity script includes the source contract. The linked-database workflow runs the pgTAP contract only after an explicitly confirmed migration apply, avoiding a pre-apply failure against an older hosted schema.

## Operational workspace

The original workspace-scope migration defines/replaces operational read RPCs. Its first implementation did not provide consistent tenant isolation for all SECURITY DEFINER branches. The later chronological sources now include:

- `20261013133000_reconcile_operational_workspace_role_resolution.sql`, which reworks role resolution and facility filters for the workspace branches.
- `20261127100500_fix_operational_workspace_facility_scope.sql`, which applies fail-closed exact-count replacements to the appointment, patient-linked, ward, bed and AI-session predicates. Facility administrators and ordinary staff are scoped to their active facility; only `system_superuser` bypasses facility selection.
- `20261201120000_scope_maternity_and_ai_workspaces_by_facility.sql`, which further scopes the AI-session branch by matching the session facility to its patient and hardens the maternity reader, which is a separate SECURITY DEFINER surface.

The forward repair has a source contract. The replacement-count checks and final runtime behavior still require clean bootstrap and upgrade replay in disposable PostgreSQL databases.

## Canonical patient-insurer linkage

The insurer migration defines `set_patient_insurance_company(uuid,uuid)`, locks the patient row, requires an active canonical insurer, updates the canonical insurer FK and legacy provider display field, and records an audit event. It grants authenticated execution only after revoking PUBLIC/anon.

The later `20261004200500_harden_remaining_clinical_workflows_v2.sql` adds `assert_patient_facility_context(_patient_id)` and changes the function search_path to empty. The current source-level contract verifies the original linkage behavior; a separate runtime test must verify the final effective function body and facility rejection behavior. The dynamic `pg_get_functiondef` text-replacement migration should be checked against the exact deployed function definition because it does not fail closed when the replacement anchor is absent.

## Canteen menu scope decision

The meal-menu tables are organization-wide in the original source: uniqueness is `(service_date, meal_period)`, and the menu-save RPC has no facility parameter. Patient portal menu reads also use the published menu. This may be intentional for centrally managed menus, but it prevents branches from publishing different menus for the same meal period/date.

Do not add facility_id or change uniqueness automatically. Confirm whether menus are intended to be centrally shared or branch-specific before designing a schema change; a branch-specific model must update menu writes, portal reads, RLS, realtime and unique constraints together.

## Validation and safety

- Three colliding source files remain preserved.
- Canteen data minimization is added as a new forward-only migration; original history is not rewritten.
- Static source contracts are wired but have not been executed in a local checkout in this review.
- pgTAP tests have not been run against PostgreSQL.
- No hosted Supabase schema or migration ledger was changed.
- Clean bootstrap and existing-install upgrade replay remain mandatory before merge or production apply.
