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
