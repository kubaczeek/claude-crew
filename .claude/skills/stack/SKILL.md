---
name: stack
description: Production rules for Next.js 16 + Supabase + Vercel apps, distilled from bugs that reached real users. Use when building or reviewing code in this stack.
when_to_use: Any change touching Next.js routes, Server Actions, proxy, caching, Supabase queries, RLS, migrations, Storage, auth, Vercel config, crons or env.
---

# Stack: Next.js 16 + Supabase + Vercel

Each rule below exists because breaking it shipped a bug. Details and code: [nextjs.md](references/nextjs.md), [supabase.md](references/supabase.md), [vercel.md](references/vercel.md). Read the one you need before writing code in that area.

## First, the version

Next.js 16 has breaking changes. Before writing framework code, read the guide in `node_modules/next/dist/docs/` for the API you touch. Don't trust memory.

## Ten rules that caused real incidents

1. **Data security lives in Postgres, not in the UI.** RLS on every table, with `TO` on every policy. Revoke Supabase's default grants and grant columns explicitly. Clients write through SQL functions, never `UPDATE` on a table. One `PATCH profiles {"role":"ADMIN"}` through PostgREST is enough to own an app.
2. **Four Supabase clients, four places.**
   - Server: cookies.
   - Proxy: refreshes the session.
   - Public: anon, no cookies.
   - Admin: service role, `server-only`, only in webhooks, crons and payments.
   A cron with a cookie client runs as anon. RLS returns `[]` and the job reports success having done nothing.
3. **`getUser()` (or `getClaims()`), never `getSession()`**, on the server. Never trust `user_metadata`.
4. **Supabase's API silently caps results at 1000 rows by default.** Counting rows in JS is a bug waiting for row 1001. Use `count: 'exact', head: true` or a `group by` RPC, and test with 1001 rows.
5. **Middleware is `proxy.ts`** (Node runtime only). Exclude static files and fonts from its matcher. `params`, `searchParams` and `cookies()` are Promises.
6. **Cache keys and tags carry the tenant.** Otherwise one tenant's page is served at another's address. `revalidateTag(tag, profile)` needs two arguments. Wrap invalidation in try/catch: in one app it threw from a payment webhook and turned it into a 500. Invalidation must never fail the caller.
7. **Redirect targets are validated by origin, not by prefix.** `startsWith('/') && !startsWith('//')` lets `/\evil.com` through. Parse with `new URL` and compare the origin.
8. **Bodies over 4.5 MB never reach a Vercel function.** Check `Content-Length` before `formData()`, cap buckets at 4 MB, and use signed upload URLs for anything bigger.
9. **Migrations are files, forward only.** Never use the SQL Editor and never edit an applied migration. Order is expand → deploy → contract: an instant rollback after a destructive migration breaks production.
10. **Nothing local may point at production.** Test configs refuse non-local database URLs before starting. Production tests need an explicit opt-in variable.

## When reviewing

Add to the generic review checklist:
- new table without RLS, policy without `TO`, or a grant wider than needed;
- service-role client imported outside server-only code;
- a list or count without pagination or `head: true`;
- `revalidateTag` with one argument, or a cache key without the tenant;
- a redirect built from user input;
- `formData()` before a size check;
- a SECURITY DEFINER function without `set search_path = ''`, or still executable by `anon`;
- a cron or webhook secret compared without checking that it is set.
