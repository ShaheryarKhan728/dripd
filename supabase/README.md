# Supabase

| Migration | What |
|---|---|
| `20261227000001_core.sql` | Tables, sign-up trigger (profile, style profile and main closet), owner checks, wear stats view |
| `20261227000002_security.sql` | Row-level security on every table, column grants so users can't change their plan, the private `closet` storage bucket |
| `20261227000003_occasions.sql` | Occasions for Pakistan, the UK, US, Canada and Australia, plus Islamic dates and wedding events for everyone |

Each user's photos live in the `closet` bucket under a folder named by their user id; storage policies allow
only that folder.

Users can't change `plan` or `coin_balance` themselves: those are for the server once payments arrive in Phase 2.

`tests/run.sh` applies the migrations to a throwaway local Postgres, with small stand-ins for Supabase's auth and
storage schemas (`tests/bootstrap.sql`), then checks that one user can't see or write another's rows or files.
