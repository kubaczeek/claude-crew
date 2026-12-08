# Supabase in production

## Clients

| Client | Where | Notes |
|---|---|---|
| server | Server Components, actions, route handlers | `@supabase/ssr` with cookies. Wrap `setAll` in try/catch, because Server Components cannot set cookies |
| proxy | `proxy.ts` | `updateSession` → `getUser()` |
| public | public pages | anon, **no cookies**. A root-domain cookie with an expired JWT leaks to tenant subdomains and blanks the page |
| admin | webhooks, crons, payments | service role, `import 'server-only'`, `persistSession: false`, created lazily |

## Privileges: deny by default

```sql
revoke all on all tables in schema public from anon, authenticated;
-- Supabase sets default grants for the migration role; without `for role` new tables still get them.
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated;
alter default privileges for role postgres in schema public revoke execute on functions from public, anon, authenticated;
grant select (id, name, slug, published_at) on public.sites to anon;
grant select on public.pages to authenticated; -- the table grant comes first; RLS then filters rows
```

- **Writes from clients go through functions** that check ownership. The table grant never includes `UPDATE`.
- **Pin it in a test:** list the functions `anon` and `authenticated` may execute, and assert that a new table gets no default grants.

## Policies and SECURITY DEFINER

```sql
create function public.is_site_owner(site uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.sites s where s.id = site and s.owner_id = (select auth.uid()))
$$;

revoke execute on function public.is_site_owner(uuid) from public, anon; -- or anyone can probe ownership via /rpc
grant execute on function public.is_site_owner(uuid) to authenticated;

create policy "owners read" on public.pages for select to authenticated
  using (public.is_site_owner(site_id));
```

- **A policy that queries a table with its own policy recurses** (error 42P17). Go through a SECURITY DEFINER helper instead.
- **Wrap argument-free calls like `auth.uid()` in `(select …)`**, so they run once per query instead of once per row. A call that takes a column (as above) still runs per row.
- **Public lists:** use an RPC with pagination rather than a table grant.

## Counting and listing

Supabase's API returns at most 1000 rows by default (PostgREST `db-max-rows`). This cap silently broke counters and truncated a backup.

```ts
const { count } = await supabase.from('orders').select('*', { count: 'exact', head: true }).eq('status', 'paid')
```

- **Grouped counts:** use one RPC, `select category_id, status, count(*) … group by 1, 2`.
- **Single row:** `maybeSingle()` when zero rows is legal.
- **Updates:** add `.select('id')` and check that something was actually updated.

## Auth

- **`getUser()` checks the JWT with the auth server** (`getClaims()` verifies it locally against the project's keys). `getSession()` only reads the cookie.
- **Email links use `token_hash` + `verifyOtp` in a route handler.** The server never sees `#error` fragments.
- **A `redirectTo` that is not on the allow-list silently falls back to Site URL.** A www/apex mismatch broke sign-up.
- **Tell `email_not_confirmed` apart from a wrong password.**
- **New key formats are `sb_publishable_` and `sb_secret_`.** Checks that expect `eyJ…` break.

## Migrations

- **File names are `YYYYMMDDHHMMSS_name.sql`, forward only.** Apply with `supabase db push`.
- **Never edit an applied file, and never paste into the SQL Editor.** It ends in `migration repair` archaeology.
- **Destructive changes go expand → deploy → contract.**

## Storage

- **Validate on the server before reading the body:** check `Content-Length` first, then generate a UUID name, take the extension from the MIME type, re-encode images (sharp also strips EXIF/GPS) and check that PDFs start with `%PDF-`.
- **Set the bucket `file_size_limit` to match the platform** (4 MB on Vercel). For bigger files use `createSignedUploadUrl` and upload from the client.
- **Private files:** a private bucket and short-lived signed URLs.
- **A DELETE policy needs a SELECT policy to work.**
- **Track uploads in a table,** so deleting a page or account deletes its files (GDPR) and orphans can be swept.

## Local stack and DB tests

- **Use unique ports per project**, so two projects never share a database.
- **Run `supabase start --ignore-health-check`** if Storage starts slowly. Give Docker at least 4 GB.
- **DB tests run against the local stack only.** The helper refuses any non-localhost URL, and the tests skip when the stack is down (`describe.skipIf(!hasLocalDb)`).
- **Test handlers against real Postgres with RLS, not mocks.** A large green unit suite once coexisted with three production blockers.
