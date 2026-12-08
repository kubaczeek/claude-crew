# Next.js 16 in production

Source of truth: `node_modules/next/dist/docs/`. Worth reading first:
- `01-app/02-guides/upgrading/version-16.md`
- `01-app/02-guides/data-security.md`
- `01-app/02-guides/server-actions.md`
- `01-app/02-guides/content-security-policy.md`
- `01-app/03-api-reference/04-functions/revalidateTag.md` and `updateTag.md` (same folder)
- `01-app/03-api-reference/01-directives/use-cache.md`
- `01-app/03-api-reference/05-config/01-next-config-js/cacheComponents.md`

## Proxy (formerly middleware)

- The file is `proxy.ts` and exports `proxy()`. It always runs on Node.
- Codemod: `npx @next/codemod middleware-to-proxy`.
- Refresh the Supabase session only on routes that need auth.
- Keep static assets out of the matcher. Fonts hitting the proxy refreshed the session on every download.

```ts
export const config = {
  matcher: ['/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp|woff2?)$).*)'],
}
```

## Async request APIs

```ts
import { cookies } from 'next/headers'

export default async function Page({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params
  const jar = await cookies()
}
```

## Server Actions and forms

- **Validate every action input with zod and check authorization, not just login.** An action is a public POST endpoint.
- **React 19 resets a form after an action.** Return the submitted `values` together with the errors, and remount the form with `key` so fields keep what the user typed.
- **Public forms on other origins** (tenant subdomains) go to a route handler with an `Origin` check, not a Server Action.
- **The action body limit is `serverActions.bodySizeLimit`.** The proxy buffers bodies up to `proxyClientMaxBodySize`.

## Caching

- **Opting out is a valid choice.** If visibility depends on time or the user, don't cache, and use `revalidatePath` after mutations.
- **Multi-tenant data: tag per tenant.**

```ts
import { revalidateTag, unstable_cache } from 'next/cache'

const getSite = (sub: string) => unstable_cache(() => load(sub), ['site', sub], { tags: [`site:${sub}`], revalidate: 300 })()
// after a mutation, never one-argument revalidateTag:
try { revalidateTag(`site:${sub}`, { expire: 0 }) } catch { /* outside a request scope it throws; never let it fail the caller, the TTL covers it */ }
```

- `updateTag` works only inside Server Actions.
- `unstable_cache` is being replaced by `use cache` + `cacheTag`. Read `cacheComponents.md` (listed above) before enabling it.

## Safe redirects

```ts
export function safeNext(next: string | null, origin: string, fallback = '/') {
  if (!next || /[\\\u0000-\u001f]/.test(next) || !next.startsWith('/')) return fallback
  const base = new URL(origin) // tolerates a trailing slash or a full URL
  const url = new URL(next, base)
  return url.origin === base.origin ? url.pathname + url.search + url.hash : fallback
}
```

## Environment variables

- **Next inlines only literal `process.env.NAME`.** Reading through an object (`process.env[key]`, destructuring) gives `undefined` in the client bundle and sometimes in production builds.
- **Validate env at the point of use**, in lazily created clients, and name the missing variable in the error. Creating clients at import time crashed a health endpoint.

## Headers

Set these in `next.config` `headers()`:
- HSTS with `includeSubDomains`;
- `X-Content-Type-Options: nosniff`;
- `X-Frame-Options`;
- `Referrer-Policy`;
- `Permissions-Policy`;
- a CSP.

A nonce-based CSP makes every page dynamic. Decide that knowingly.

## Small traps

- **A folder starting with `_` is private.** `app/api/_sys` is a silent 404. Add a test that the route answers.
- **`next dev` locks `distDir`.** Give e2e its own build directory.
- **`next dev` rewrites `AGENTS.md`.** Commit that block, or it reappears in every diff.
- **When editing `next.config`, keep the existing loaders.** Losing the Tailwind turbopack loader shipped an unstyled admin panel.
