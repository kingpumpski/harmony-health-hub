# AI provenance and attending-history source review — 2026-12-01

## Scope

Read-only review of these current-main migration sources involved in duplicate timestamp groups:

- `20260912010000_phase8_ai_clinical_provenance.sql`
- `20260912021000_attending_patient_history_summary.sql`

The review inspects SQL source only. It does not establish deployed schema state, execute migrations, or substitute for authenticated multi-facility tests.

## Finding A — AI session UPDATE policy has an OR-precedence authorization bypass

The policy `AI session owners update drafts` has this WITH CHECK expression:

```sql
(created_by = auth.uid() OR public.has_role(auth.uid(), 'admin'::public.app_role))
AND reviewed_by IS NULL OR reviewed_by = auth.uid()
```

PostgreSQL evaluates AND before OR. The expression therefore means:

```sql
((created_by = auth.uid() OR is_admin) AND reviewed_by IS NULL)
OR reviewed_by = auth.uid()
```

It does **not** mean that ownership/admin authorization is always required. An authenticated user can satisfy the final `reviewed_by = auth.uid()` branch without being the session creator or an administrator. Since this is an UPDATE policy, that branch can permit updating the row, not merely attaching a review. The policy name's "update drafts" intent is also not enforced: there is no condition requiring the old and new rows to remain in draft/unreviewed state.

The `touch_ai_clinical_session()` trigger does not close this gap. It requires a non-null reviewer for reviewed statuses, but does not require `reviewed_by = auth.uid()`, enforce reviewer role, preserve immutable creator/patient/input provenance, or constrain which columns a creator may change after analysis.

**Disposition: blocking security defect.** The policy needs explicit parentheses and a state/column-level authorization design. Separate draft-owner edits from clinician review transitions. Review transitions should use a narrowly scoped RPC that checks authenticated reviewer role, facility access to the patient/session, allowed status transitions, and actor identity. The database should prevent changes to immutable provenance fields after creation. Add tests proving an unrelated user cannot update a session by setting `reviewed_by` to their own UUID, cannot rewrite input/output/provenance, and cannot approve their own work unless policy explicitly permits it.

## Finding B — AI event actor FK conflicts with ON DELETE SET NULL

The `ai_clinical_events.actor_id` column is declared:

```sql
actor_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE SET NULL
```

Deleting an auth user causes the FK action to set referencing actor IDs to NULL, which violates the column's NOT NULL constraint. This can prevent user deletion. Choose a consistent retention contract: make actor_id nullable if preserving events without an active account is intended, or use a deliberate immutable actor identifier/snapshot strategy. Do not combine NOT NULL with ON DELETE SET NULL. Add a user-deletion regression test in a disposable database.

**Disposition: blocking schema defect** for the current migration definition.

## Finding C — attending history RPC lacks facility-level authorization

`get_attending_patient_history(UUID, UUID)` is SECURITY DEFINER and grants authenticated EXECUTE. It checks that the caller has one of five broad clinical roles, then fetches a patient by ID and aggregates encounters, diagnoses, abnormal lab results, prescriptions, vital signs, and admissions. It does not verify that the caller has active membership/access to the facility that owns the patient, nor scope the underlying records to an authorized facility.

Because SECURITY DEFINER executes with the function owner's privileges, callers must not rely on underlying table RLS to enforce tenant isolation. A clinician with one of the allowed roles may be able to request another facility's patient UUID and receive sensitive history.

**Disposition: blocking tenant-isolation concern.** Add an explicit active-facility/authorized-patient check using the canonical facility-membership model, and scope every underlying dataset consistently. Test cross-facility denial for every returned section, not only the patient header.

## Related duplicate-timestamp implications

The two files above share timestamp `20260912010000` with the anaesthetic assessment foundation migration. The attending-history RPC shares `20260912021000` with the global HIMS operations migration. These are separate feature definitions, not interchangeable versions. Do not resolve the duplicate identities by deleting one migration or arbitrarily changing timestamps. First repair and test the SQL/security defects, then establish canonical order and assign unique forward-only identities through a reviewed migration plan.

## Required test matrix

1. AI session: owner can edit an allowed draft; unrelated clinician cannot update it by setting `reviewed_by`; admin and authorized reviewer behavior is explicit.
2. AI review: reviewer role and facility membership are checked; invalid transitions and self-approval policy are enforced; immutable provenance cannot be rewritten.
3. AI events: deleting an auth user follows the intended actor-retention contract without FK/NOT NULL failure.
4. Attending history: authorized clinician in facility A can access facility A patient; same role in facility B is denied access to facility A patient and all aggregated datasets.
5. Execute tests under real authenticated roles with RLS enabled; SECURITY DEFINER functions must be tested as callers, not only as database owner.
6. Run clean bootstrap and existing-install upgrade independently in disposable databases.

## Safety and disposition

- AI session UPDATE policy: **blocking authorization defect**.
- AI event actor FK: **blocking schema defect**.
- Attending history RPC: **blocking facility-isolation concern**.
- No SQL was modified or executed in this review.
- No production data, schema, or hosted migration ledger was changed.
