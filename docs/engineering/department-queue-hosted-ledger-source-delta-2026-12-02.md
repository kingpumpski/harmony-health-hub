# Department queue hosted-ledger source delta — 2026-12-02

## Scope

Follow-up to the 16-candidate hosted-ledger body comparison. This note covers only:

- Local duplicate candidate: `20260930012000_harden_department_queue_multirole.sql`
- Same-name hosted ledger entry: version `20260930011120`
- Existing forward repair: `20261127100400_fix_department_queue_facility_scope.sql`
- Current caller: `src/pages/DepartmentQueue.tsx`

## Exact source difference

The diagnostic lexical-token comparison found the local and hosted SQL bodies share the same token sequence except for the function's `search_path` setting:

| Source | Function setting |
|---|---|
| Local duplicate candidate `20260930012000` | `SET search_path = ''` |
| Hosted ledger version `20260930011120` | `SET search_path = pg_catalog, public` |

The local candidate is therefore **not** the exact hosted source body, despite the same normalized migration name. The empty search path is a tighter name-resolution boundary. The local function's application objects are schema-qualified (for example, `public.has_role`, `public.user_roles`, `public.profiles`, `public.department_queues`, `public.service_orders`, and `public.patients`); built-in functions resolve through PostgreSQL's implicit `pg_catalog` lookup.

This finding is limited to source comparison. It does not establish which exact body was installed in any environment.

## Forward-only disposition already present

The later forward migration `20261127100400_fix_department_queue_facility_scope.sql` independently re-establishes the hardened execution contract:

- `SECURITY DEFINER SET search_path = ''`
- Preserves `get_department_queue(text, integer)` and its return columns
- Requires an active facility for ordinary callers
- Requires queue, service order, and patient facility IDs to match
- Limits cross-facility bypass to `it_admin` and `system_superuser`
- Preserves authenticated-only RPC execution

The source regression contract `scripts/department-queue-facility-repair-contract.mjs` pins the RPC signature, empty search path, three-way facility predicate, platform-role bypass, role checks, and ACL.

The current page invokes the RPC with `_department` and `_limit`; it does not directly query the queue tables for patient rows.

## Required validation

The static contract is source evidence only. Once the historical identity gate is resolved, validate in disposable PostgreSQL:

1. The effective installed function definition and `proconfig` search path.
2. Authenticated execution and rejection of `anon`/PUBLIC execution.
3. Same-facility queue/service-order/patient rows are returned.
4. Cross-facility and unassigned rows are excluded for ordinary facility users.
5. Facility admins remain facility-scoped; only the designated platform roles can bypass.
6. The UI RPC argument and return shape remains compatible.

## Safety boundary

- Do not rewrite or rename the historical duplicate candidate to make it look like the hosted source.
- Do not infer deployment provenance from the same-name ledger row.
- Do not apply the forward migration to the hosted database from this review.
- No migration was executed and no database was modified.
- The 21 duplicate timestamp groups continue to block clean replay; PR #444 remains draft and unmergeable.
