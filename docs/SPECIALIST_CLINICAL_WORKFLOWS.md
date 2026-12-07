# Specialist clinical workflow foundation

This change establishes the database foundation for physiotherapy, ophthalmology, dentistry and dietetics without writing to live patient records.

## Included
- Adds specialist values to `public.app_role` in a separate migration so PostgreSQL can commit enum changes before the values are referenced.
- Adds encounter-linked specialty assessment tables, physiotherapy treatment packages, specialist review tracking and dietary meal orders.
- Adds specialty and session-package metadata to `service_tariffs`.
- Enables RLS on each new clinical table and restricts access to the active facility plus the matching specialist role (or existing administrative troubleshooting roles).
- Adds indexes for patient history, review queues and kitchen meal-order queues.

## Important integration boundary
This is the schema foundation, not the entire end-to-end feature. The React dashboards/forms, role-assignment UI, transactional billing materialization, appointment booking, radiology/lab order RPCs, pharmacy prescription routing, kitchen acknowledgement workflow and browser end-to-end tests must be added in subsequent slices. `specialist_review_sessions.source_assessment_id` deliberately remains a UUID until the polymorphic source is modeled; application RPCs must validate the source against the specialty and facility before use.

## Deployment
Do not apply automatically to the connected database. Review the existing role resolver, tariff schema, active-facility helper, policies, and migration history first; then apply migrations in order in a controlled environment and verify with authenticated users from each role and facility.

## Shared workflow-readiness evaluator

`src/lib/himsWorkflow.ts` now exposes a pure `evaluateClinicalWorkflowReadiness` function for configurable encounter, assessment, results-review, treatment, medication, documentation, disposition, follow-up and specialty steps.

- Required steps and all of their transitive prerequisites must be complete before an open record is reported ready to sign.
- A signed record is reported ready to close only when the same required workflow dependency set is complete; signed and closed records are read-only in this evaluator.
- An unrelated optional step does not block completion. An optional step used as a prerequisite still blocks its dependent required workflow until it is completed or explicitly marked not applicable.
- Unknown dependencies, duplicate step IDs, duplicate dependency edges, invalid states/domains, and dependency cycles fail closed.
- The evaluator returns readiness information only. It does not persist steps, sign/close records, or replace server-side authorization, audit, clinician judgment, or approved clinical protocols.

The focused source contract is `scripts/clinical-workflow-readiness-contract.mjs`, registered as `npm run test:clinical-workflow-readiness` and in the Quality workflow. Persistence, specialty-specific configuration, server-side sign/close enforcement, and end-to-end workflow integration remain separate future work and must use the existing facility-aware clinical lifecycle RPCs.
