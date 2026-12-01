# Duplicate migration source review: 20260929200000 — canteen RBAC, role dashboard and default function ACLs

## Scope and disposition

Three independent SQL migrations share version `20260929200000`:

- `20260929200000_fix_canteen_menu_rbac_realtime.sql`
- `20260929200000_role_dashboard_kpi_cleanup.sql`
- `20260929200000_secure_default_function_execute_privileges.sql`

They alter different objects and represent distinct security/operational scopes. No same-object DDL replacement conflict was found. Preserve all three; the shared timestamp remains blocked on hosted migration identity and deployment provenance.

## Canteen menu RBAC and realtime

The canteen migration:
- Pins the `has_role(uuid, app_role)` helper search path.
- Replaces menu and menu-item SELECT policies with role checks through `current_user_has_role`.
- Restricts the private realtime broadcast topic to authenticated admin/canteen roles.
- Corrects the earlier topic mismatch between the realtime publisher and private channel authorization.

Existing `scripts/canteen-rbac-realtime-contract.mjs` checks the policy helper and the UI's private channel/authentication setup. Canteen patient-order facility scoping and data minimization are separately covered by later forward migrations and their contracts.

## Role dashboard KPI cleanup

The dashboard migration replaces `get_role_dashboard_summary()` with a SECURITY INVOKER summary function. It returns role-specific KPI cards and therefore remains subject to the caller's RLS policies.

The function's no-argument compatibility path selects the earliest assigned role. The later `20260929203000_active_dashboard_role_context.sql` derives `get_role_dashboard_summary_for_role(text)`, validates the requested role against `user_roles`, and exposes an authenticated-only RPC. The frontend uses the requested active role rather than trusting an arbitrary role supplied by the client.

Later migrations extend dashboard roles and system-superuser behavior. Existing `scripts/role-dashboard-contract.mjs` covers role validation, UI routing, and service-order status compatibility. Runtime verification should still confirm the final effective function definitions and that all dashboard source tables retain the intended RLS boundaries.

## Secure default function EXECUTE privileges

The default-privilege migration revokes future function EXECUTE defaults from PUBLIC, anon and authenticated for functions created by `postgres` and `supabase_admin` in schema `public`.

Important scope limits:
- ALTER DEFAULT PRIVILEGES affects future objects created by the named owner roles; it does not retroactively revoke EXECUTE on existing functions.
- Other function-owning roles are outside this migration's explicit scope and need equivalent audited defaults if they create public-schema functions.
- Application RPCs created after this migration must explicitly grant EXECUTE to the intended role after their authorization contract is reviewed.

The existing `scripts/default-function-execute-contract.mjs` checks the six default-privilege statements and both owner roles. Separate existing-function ACL contracts remain necessary.

## Validation and safety

- Preserve all three historical migration files.
- Existing canteen RBAC, dashboard role and default function-execute source contracts are retained.
- This review does not claim that the contracts or SQL were executed.
- Hosted migration identity/order remains unproven until the uploaded ledger and deployment evidence are compared.
- No hosted Supabase schema or migration ledger was changed.
- Clean bootstrap and existing-install upgrade replay remain required before merge or production apply.
