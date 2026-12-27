# Dripd

Photograph your clothes once; every morning Dripd suggests what to wear from the weather, your calendar and the
day's dress code. Built for desi and Western clothes alike, for men and women of every age. Launching in Pakistan
first, then the UK, US, Canada and Australia through a country setting.

| Folder | What | Status |
|---|---|---|
| `ai-service/` | Python service: garment cut-outs (BiRefNet), tagging (FashionCLIP), multi-garment detection (Florence-2), the outfit engine, weather (MET Norway) | Phase 0 |
| `supabase/` | Database schema, row-level security, storage bucket, occasions per country | Phase 0/1 |
| `app/` | Flutter app for Android and iPhone | Phase 1 |
| `docs/` | Tag set, outfit rules, the Phase 0 test set, licences | |
| `testset/` | Where the 1,000 labelled test photos go (`manifest.example.jsonl` shows the format) | Waiting for photos |

## How it fits together

```
Phone (Flutter) ──── login, closet data, photos ────▶ Supabase (Postgres + pgvector, Auth, Storage)
      │
      └── user's token ──▶ AI service (GPU) ──▶ MET Norway (weather, cached by area)
                            cut-out, tags, outfits
```

1. **Add clothes**: the app sends a photo to the AI service, which cuts out each garment and returns its top three
   guesses for category, colour, pattern, fabric, embroidery and sleeves. The user checks them; the app saves the
   item, its cut-out and embedding to Supabase, and any corrections to `tag_corrections`.
2. **Today**: the app reads today's phone calendar events and the user's weekday dress codes, gets the weather from
   the AI service, and asks it for outfits. The engine drops anything that breaks the pairing, modesty, weather,
   laundry or repeat rules (`docs/pairing-rules.md`) and ranks the rest. "Wear this" logs the outfit to the
   calendar.

## Set up

1. **Supabase**: self-host with Supabase's official Docker setup (or use a project), then apply
   `supabase/migrations/` in order (`supabase db push`, or run them with `psql`).
2. **AI service**: see `ai-service/README.md`. Needs the Supabase JWT secret and a GPU.
3. **App**: see `app/README.md`. Built with the Supabase URL, anon key and the AI service URL.

## Tests

```bash
cd ai-service && python -m venv .venv && .venv/bin/pip install -e '.[dev]' && .venv/bin/pytest
supabase/tests/run.sh            # needs local Postgres 15+ with pgvector
cd app && flutter test
```

CI runs all three on every push (`.github/workflows/ci.yml`).

## Phase 0 gate

Phase 1 testing with real users starts once tags are right about 85% of the time for desi and Western, men's and
women's clothes. That needs the 1,000-photo test set: `docs/test-set.md` says what to collect and how to run the
report.
