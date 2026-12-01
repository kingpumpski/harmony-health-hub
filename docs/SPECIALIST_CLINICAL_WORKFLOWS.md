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

The shared clinical workflow readiness evaluator in `src/lib/himsWorkflow.ts` accepts configured steps for encounter identity, assessment, results review, treatment, medication reconciliation/administration, documentation, disposition, follow-up and specialty-specific work. It reports incomplete steps and unmet prerequisites; it does not diagnose, prescribe, administer medication, create orders, or sign/close records. Clinical teams must configure which steps are required under approved local protocols, and signed/closed records remain read-only through this evaluator. The current specialist forms do not yet persist this checklist or cover optometry and orthopedics; those integrations require their own reviewed schema and access contracts.

Physiotherapists, ophthalmologists, dentists and dieticians may review and acknowledge only completed radiology reports and approved laboratory results in their authorized facility context. This report-review access does not grant laboratory worklist, specimen, result-entry, approval, radiology acquisition or report-completion privileges. The forward migration `20261201090000_enable_specialist_clinical_result_review.sql` must pass the reviewed migration-parity and clean-replay workflow before deployment; do not apply it directly to the connected database.

## Deployment
Do not apply automatically to the connected database. Review the existing role resolver, tariff schema, active-facility helper, policies, and migration history first; then apply migrations in order in a controlled environment and verify with authenticated users from each role and facility.
