# Vercel in production

## Region and runtime

- **Pin the region next to the database** (`regions: ["fra1"]` for Supabase Frankfurt). A mismatch adds 250–300 ms to every render.
- **Use the Node runtime.** Edge is deprecated and the proxy cannot run there. Functions default to a 300 s timeout.

## Limits

- **Request and response bodies cap at 4.5 MB.** Shrink images in the browser, cap the bucket at 4 MB and use signed upload URLs above that.
- **In-memory rate limiting does not work.** Many instances share the traffic, so use the database or a KV store.

## Crons

```ts
import { timingSafeEqual } from 'node:crypto'
import { createAdminClient } from '@/lib/supabase/admin'

export const runtime = 'nodejs'
export const maxDuration = 300
export async function GET(req: Request) {
  const secret = process.env.CRON_SECRET
  if (!secret) return new Response('misconfigured', { status: 500 }) // or "Bearer undefined" would pass
  const got = Buffer.from(req.headers.get('authorization') ?? '')
  const want = Buffer.from(`Bearer ${secret}`)
  if (got.length !== want.length || !timingSafeEqual(got, want)) return new Response('unauthorized', { status: 401 })
  const db = createAdminClient() // crons send no cookies, so a cookie client is anon and sees nothing
  // process in batches, send a heartbeat, alert on failure
}
```

- **Keep crons few, each with a heartbeat.** A cron that silently does nothing looks exactly like one that works.

## Environment variables

- **Changes apply only after a redeploy.**
- **Verify values through a health endpoint, not `vercel env ls`.** It shows "Encrypted" even for empty values, and sensitive values come back empty from `env pull`.
- **Older CLIs saved `""` from non-interactive `env add`.** Use `--value` on current versions and check the result.

## Deploys

- **If the project is not Git-connected, a push builds nothing.** Production once sat on months-old code.
- **Deploy with a script:**
  1. run the gates (typecheck, lint, tests, build);
  2. require a clean tree;
  3. deploy with the commit in env;
  4. poll the health endpoint until it reports *this* commit;
  5. notify the team.
- **Instant rollback does not roll back the database.** Pair it with expand/contract migrations.

## Before the first paying customer

- **Get a Pro plan for commercial use and for database backups (PITR).** Free Supabase projects pause when idle and have no backups.
- **Set up transactional email over your own SMTP** (the built-in one sends a few emails per hour) and use DMARC stricter than `p=none`.
