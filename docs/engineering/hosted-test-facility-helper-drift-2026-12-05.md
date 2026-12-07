# Hosted test-facility helper drift — 2026-12-05

## Finding

A read-only catalog inspection of hosted Supabase project `ygqoptvezotdqhtimdkr` found that the deployed facility helpers still do not enforce the TEST-0001 boundary before all other facility-access paths.

The hosted `public.current_user_facility_id()` evaluates the `system_superuser` branch before `hms_current_user_is_test_user()`. The hosted `public.has_facility_access(uuid,uuid)` expresses the test-facility check as one OR condition alongside the system-superuser and membership checks. A test identity that satisfies a later membership branch can therefore pass the helper for a non-test facility.

## Read-only evidence

At the time of inspection:

- Test mode was enabled.
- 14 enabled test identities were present.
- No enabled test identity also held the `system_superuser` role.
- One enabled test identity had an active-facility selection outside TEST-0001.
- One enabled test identity had two active memberships outside TEST-0001.
- 13 enabled test identities had a TEST-0001 membership.

These are aggregate counts only; no user identifiers or patient data are recorded here. The presence of a non-test active facility/membership is sufficient to keep the hosted helper behavior classified as a security blocker. This inspection did not attempt an authenticated exploit or change any records.

## Existing forward-only candidate

The branch already contains `supabase/migrations/20261203150000_enforce_test_user_facility_helper_boundaries.sql`. Its intended correction is structurally appropriate:

1. `current_user_facility_id()` evaluates test identity first.
2. `has_facility_access()` uses a CASE branch that returns only TEST-0001 access for enabled test identities, rather than OR-ing the test check with membership/superuser paths.
3. `current_user_has_facility_access()` and the private facility-data-scope helper apply the same test-first rule.
4. `set_active_facility_context()` rejects attempts to select a facility other than TEST-0001 for test identities.
5. Clinician imaging/lab result RPCs do not use legacy ownership fallback for test identities.
6. The migration explicitly restores intended function execution grants.

## Deployment gate

- The migration is a repository candidate, not a verified hosted migration.
- Do not mark this issue resolved based on source presence or static contracts.
- Do not manually edit the Supabase migration ledger or use migration repair to force parity.
- Keep production deployment blocked until the historical migration provenance/replay blockers are resolved and a reviewed clean preflight proves the exact migration sequence.
- After an authorized deployment, re-query the live definitions and execute authenticated regression tests covering a test identity with a non-test active facility and non-test membership, plus a test identity carrying an elevated role. Verify both `current_user_facility_id()` and `has_facility_access()` deny all non-TEST-0001 access.
- No hosted schema, data, grants, functions, or migration ledger were changed during this inspection.

## Related candidate

`supabase/migrations/20261203150000_enforce_test_user_facility_helper_boundaries.sql`

## Follow-up exact-definition verification — 2026-12-07

A read-only `pg_get_functiondef` inspection reconfirmed the deployed function bodies:

- `current_user_facility_id()` selects the `system_superuser` path before evaluating `hms_current_user_is_test_user()`.
- `has_facility_access(uuid,uuid)` uses an OR expression: the TEST facility check is one branch, with system-superuser and active-membership checks as additional branches.
- `current_user_has_facility_access(uuid)` has a test-facility branch but also ORs in `has_facility_access(...)` and private `patient_read` facility-data scope. It is a broad facility-read helper, not a transfer-specific permission.
- `has_facility_access` and `current_user_has_facility_access` retain `search_path = 'pg_catalog, public'` in the hosted definitions. The branch's forward correction for these exact function identities is not deployed.

No function definitions, ACLs, schemas, data or migration ledger were changed. The staged correction remains a candidate until migration provenance and clean replay are resolved.
