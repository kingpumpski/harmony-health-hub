# AI provenance and attending-history source review — corrected 2026-12-01

## Scope

This is a corrected, ordered-source review of:

- `20260912010000_phase8_ai_clinical_provenance.sql`
- `20260912011500_phase8_ai_review_security_hardening.sql`
- `20260912012000_phase8_ai_session_integrity.sql`
- `20260921100000_clinical_read_context_linkage_hardening_clean.sql`
- `20261001102331_harden_patient_clinical_ai_billing_context.sql`
- `20261002053306_patient_history_readonly_facility_context.sql`
- `20260930143000_harden_remaining_public_security_definer_execution_boundaries.sql`

The earlier version of this report treated initial definitions as if they were the final effective definitions. That was incorrect. Later migrations materially replace both the AI session update policy and the attending-history RPC. The findings below reflect the ordered source lineage, not a live database inspection.

## Finding A — AI session UPDATE policy: initial defect superseded by a later correction

The original `AI session owners update drafts` policy in `20260912010000` contained an AND/OR precedence defect. However, `20260912012000_phase8_ai_session_integrity.sql` drops that policy and replaces it with `AI session owners update request state`.

The replacement policy requires creator/admin authorization in both USING and WITH CHECK, limits the old and new row state to `draft` or `analysis_requested`, requires `review_status = 'not_reviewed'`, and requires `reviewed_by IS NULL`. The migration also adds a trigger validating completed output/provenance and directs completion through a controlled RPC.

**Corrected disposition:** the original precedence finding is **superseded in the source lineage**, not a current confirmed defect. Keep regression tests for the effective final policy and test it under authenticated roles after full ordered replay.

## Finding B — AI event actor FK: confirmed schema defect and forward correction added

The original `ai_clinical_events.actor_id` is declared NOT NULL with `ON DELETE SET NULL`. That combination can block deletion of a referenced auth user.

**Correction added:** `20261201110000_preserve_patient_audit_and_ai_event_retention.sql` drops NOT NULL from `actor_id`, preserving the existing SET NULL retention behavior. The migration is forward-only and does not rewrite historical event rows.

A database contract now verifies actor nullability and FK delete behavior. The clean-bootstrap and existing-install replay must still be run in disposable databases before this correction is considered validated.

## Finding C — attending history facility isolation: later migration closes the previously reported gap

The initial `get_attending_patient_history` definition did not enforce patient facility context. Later migrations change that:

- `20261001102331_harden_patient_clinical_ai_billing_context.sql` installs a version that calls `assert_patient_facility_context(_patient_id)`.
- `20261002053306_patient_history_readonly_facility_context.sql` replaces the locking helper call with `assert_patient_facility_read_context(_patient_id)` for STABLE read functions. The read helper checks authentication, patient active state, resolved facility attribution, and active facility context; admin/IT-admin bypass is explicit.

**Corrected disposition:** the earlier claim that the final attending-history RPC lacks facility checks is **superseded by later source**. The RPC must still be tested under real facility A/B authenticated contexts, including all aggregated sections, after clean replay and upgrade.

## Additional AI review RPC note

`review_ai_clinical_session` was introduced as a SECURITY DEFINER workflow in the early AI review migration. The later `20260930143000` hardening migration revokes EXECUTE from PUBLIC, anon, and authenticated. Do not treat the early GRANT as the final client execution surface. Any future server-side caller must be reviewed separately for patient facility context and actor authorization.

## Forward correction: patient audit DELETE retention

The same additive migration `20261201110000_preserve_patient_audit_and_ai_event_retention.sql` corrects both patient audit trigger functions. For DELETE events, the newly inserted audit record uses a NULL patient foreign key while retaining the operation, actor, timestamp, and changed-field marker. Both audit foreign keys are explicitly nullable with `ON DELETE SET NULL`.

The database contract `supabase/tests/database/patient_audit_ai_event_retention_contract.sql` and Node source contract `scripts/patient-audit-ai-event-retention-contract.mjs` cover the intended constraints and function definitions. The Node contract is wired into `npm run test:migration-parity`.

## Related duplicate-timestamp implications

The duplicate timestamp groups remain a separate migration identity blocker. Do not resolve them by deleting historical files or arbitrarily renumbering them. The new correction is additive, but it does not authorize replay while the historical identity gate remains red.

## Required validation

1. Run `node scripts/patient-audit-ai-event-retention-contract.mjs`.
2. Run the database contract after clean bootstrap and after an existing-install upgrade in disposable databases.
3. Perform an authenticated patient DELETE test and verify both audit event stores retain the event with NULL patient linkage.
4. Verify auth-user deletion retains AI events with NULL actor linkage.
5. Re-test AI draft/request state transitions and ensure unrelated users cannot update sessions or manufacture review state.
6. Test attending-history reads for same-facility allow and cross-facility deny, including all aggregate result sets.
7. Verify the final effective SECURITY DEFINER privileges and search paths after the complete migration replay.

## Safety and disposition

- Initial AI session UPDATE policy defect: **superseded by 20260912012000 in source lineage**.
- AI event actor nullability: **forward correction added; runtime validation pending**.
- Initial attending-history facility gap: **superseded by 20261001102331 and 20261002053306 in source lineage**.
- Patient audit DELETE FK defect: **forward correction added; runtime validation pending**.
- No production data, schema, or hosted migration ledger was modified.
