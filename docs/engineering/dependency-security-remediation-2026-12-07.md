# Dependency security remediation assessment

Updated: 2026-12-07

## Evidence

The GitHub Actions Quality workflow for commit 35a704f69e461c18937bcc22b57b81874c6e5d8c completed successfully. Its retained npm-audit-report artifact reports 10 advisories: 3 high and 7 moderate. The artifact was inspected and the package lock was checked at the same branch revision.

| Package | Locked version | Directness | Severity | Assessment |
|---|---:|---|---|---|
| vite | 5.4.21 | Direct dev dependency | High | Fix recommendation is Vite 8.4.1; major upgrade needs plugin, build, dev-server and deployment compatibility validation |
| react-router-dom / react-router | 6.30.6 | Direct / transitive | High / moderate | Fix recommendation is React Router 7.18.7; route loaders, navigation, redirects, nested routes and lazy chunk recovery require regression testing |
| zod | 3.25.76 | Direct runtime dependency | High | Fix recommendation is Zod 4.6.7; schema APIs, coercion, error handling, resolver integrations and data-import validation require compatibility review |
| drizzle-kit | 0.31.11 | Direct dev dependency | Moderate | Pulls deprecated @esbuild-kit/esm-loader and @esbuild-kit/core-utils; do not accept npm's suggested downgrade to 0.18.1 without checking configuration and generated SQL workflows |
| esbuild | 0.18.20 nested under @esbuild-kit/core-utils | Transitive dev dependency | Moderate | The nested version is in the advisory range; remove or replace the deprecated dependency chain rather than masking it with an unreviewed override |
| @tailwindcss/typography | 0.5.20 | Direct dev dependency | Moderate | Nested postcss-selector-parser is 6.0.10, while the root copy is 6.1.6; verify an override or compatible plugin release before lockfile change |

The report also records a nested esbuild 0.21.5 under the Vite 5 dependency chain and additional esbuild copies under other tools. The package lock has several separate esbuild versions, so fixing only the root copy would not close every advisory.

## Remediation order

1. **Contain and inventory:** retain the audit artifact and lockfile snapshot; keep the audit visible in CI. Do not suppress the findings or equate a successful production build with dependency safety.
2. **Low-risk transitive cleanup:** resolve the nested typography parser and deprecated Drizzle/esbuild chain using compatible maintained releases. Regenerate the lockfile with the repository's pinned Node/npm toolchain and run install reproducibility, typecheck, lint, migration source contracts and build.
3. **React Router major migration:** plan v6-to-v7 as a dedicated compatibility change. Inventory route definitions, loaders/actions, redirects, useNavigate, lazy routes, basename/GitHub Pages behavior and error boundaries. Add route regression coverage before changing the lockfile.
4. **Vite major migration:** evaluate Vite 8 and the React SWC plugin, PostCSS/Tailwind pipeline, test scripts, build output and Vercel/GitHub Pages deployment. Validate dev-server configuration and production chunk behavior.
5. **Zod major migration:** inventory schema constructors and parsing APIs, @hookform/resolvers, API payload validation, CSV/import pipelines and error formatting. Migrate in a separate change with focused tests for each boundary.
6. **Re-audit:** require a fresh npm audit --json, clean npm ci, full Quality workflow, route/build smoke tests and deployment preview after each compatibility group.

## Explicit non-actions

No dependency versions, package manifest, lockfile, application routes, validation schemas or deployment configuration were changed in this assessment. No npm audit fix --force or blind major-version upgrade was applied. The advisories remain open engineering work, not accepted risk.

## Current verification

- Quality workflow: successful after the supplier-evidence input-validation lint correction.
- Typecheck and lint: successful on the verified commit.
- Operational source contracts and production build: successful in that workflow.
- Vercel preview status: successful.
- Database migration replay: still blocked independently by duplicate migration versions; no pgTAP execution is implied by this Quality result.

## Compatibility gate refinement — 2026-12-08

A fresh inspection of the branch's current `package.json`, `package-lock.json`, Vite config, Drizzle config and application route root refined the proposed remediation order. This is a source/lockfile inspection, not a fresh network audit; the ten advisory count above remains the last verified audit result until a new CI audit artifact is available.

### Verified dependency relationships

| Area | Current lock/config evidence | Engineering consequence |
|---|---|---|
| Vite | Vite `5.4.21`; `@vitejs/plugin-react-swc` `3.11.0` declares peer support for Vite `^4 || ^5 || ^6 || ^7`; `vite.config.ts` uses this plugin plus the MCP plugin and two custom build plugins | Do not upgrade Vite to 8 while retaining this plugin version. First identify a compatible React/SWC plugin and validate MCP plugin compatibility, custom `writeBundle`/ `closeBundle` hooks, compression artifacts, GitHub Pages fallback and Vercel output. |
| React Router | `react-router-dom` and `react-router` `6.30.6`, `@remix-run/router` `1.23.4`; `src/App.tsx` uses `BrowserRouter`, `Routes`, `Route`, `Navigate` and 78 lazy page declarations | This is a declarative route tree with extensive lazy loading. Keep the v6 baseline until a route-by-route compatibility inventory and regression suite cover nested guards, redirects, basename behavior, deep links and chunk recovery. |
| Zod | Root runtime dependency is `^3.25.76`; the lock also contains nested Zod `4.6.7` under MCP packages | The presence of nested Zod 4 does not prove application compatibility. Application imports and schema/resolver boundaries must be inventoried separately before changing the root major. |
| Drizzle Kit | `drizzle-kit` `0.31.11` depends on `@esbuild-kit/esm-loader` `^2.5.5`; that package resolves `@esbuild-kit/core-utils` `3.3.2`, which pins nested esbuild `~0.18.20`. Drizzle config is a small PostgreSQL schema/output/URL configuration. | The vulnerable nested esbuild path is introduced by a deprecated loader chain. A safe fix must remove that chain through a maintained Drizzle Kit release or a verified compatible alternative; do not downgrade Drizzle Kit merely because npm proposes it. |
| Tailwind Typography | `@tailwindcss/typography` `0.5.20` depends on `postcss-selector-parser` `6.0.10`; root parser is `6.1.6` | A narrowly scoped override may be possible because both are v6, but first verify the advisory's fixed range and plugin regression behavior. Do not assume the root copy fixes the nested copy. |

### Revised remediation sequence

1. Resolve the deprecated Drizzle loader/esbuild chain first, after selecting a maintained compatible Drizzle Kit release and validating the existing schema/output workflow. Keep the migration URL environment-only; never add credentials to config or CI logs.
2. Validate the Tailwind Typography parser fix independently. Prefer a compatible maintained plugin release; use an explicit override only when its semver range, package tests and production CSS output are verified.
3. Complete the application-wide Zod v3 usage inventory, including form resolvers, CSV/bulk imports, RPC/API payloads and error formatting. Migrate schema groups with fixture tests before changing the root version.
4. Complete React Router v7 compatibility inventory and tests before changing either router package. Preserve the current v6 lock until deep-link, route-guard and lazy-chunk tests pass.
5. Resolve Vite only after the SWC plugin and MCP integration explicitly support the target major. Vite 8 is not currently a drop-in change with the locked SWC plugin peer range.
6. After each isolated dependency group: regenerate the lock with the repository's Node 24 toolchain, run clean `npm ci`, typecheck, lint, focused contracts, full Quality, fresh `npm audit --json`, and a deployment preview.

### Scope and non-actions

This review made no dependency, lockfile, source, build, route, migration or deployment changes. It does not declare any advisory remediated. The latest PR preview status was successful at the time of inspection, but a successful preview does not validate npm advisory closure or database replay.
