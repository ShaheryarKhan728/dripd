# Dripd AI service

One FastAPI service on a GPU server. It cuts garments out of photos, tags them, suggests outfits and fetches the
weather. Every route except `/health` needs the user's Supabase access token.

| Route | Does |
|---|---|
| `POST /v1/items/analyze` | Photo in (multipart `photo`, optional `multi=true` for a mirror selfie); for each garment: a PNG cut-out, the top 3 guesses for each tag, a 512-d embedding |
| `POST /v1/outfits/suggest` | Closet, day, dress code or occasion, weather, modesty settings and wear history in; the best outfit and two alternatives out |
| `POST /v1/outfits/validate` | Warnings for an outfit the user built |
| `GET /v1/weather` | The day's weather from MET Norway, cached by area |
| `GET /v1/taxonomy` | The tag set |

## Code

| File | What |
|---|---|
| `dripd_ai/taxonomy.py` | The tag set (see `docs/tag-set.md`) |
| `dripd_ai/rules.py` | Hard outfit rules (see `docs/pairing-rules.md`) |
| `dripd_ai/engine.py` | Builds, filters and scores outfits |
| `dripd_ai/colour_harmony.py` | Colour pairing scores |
| `dripd_ai/weather.py` | MET Norway client and daily summary |
| `dripd_ai/vision/` | BiRefNet cut-outs, Florence-2 detection, FashionCLIP tags, pixel colours |
| `dripd_ai/evaluate.py` | The Phase 0 accuracy report (see `docs/test-set.md`) |

## Develop

The rules engine and tests need no models or GPU:

```bash
python -m venv .venv && .venv/bin/pip install -e '.[dev]'
.venv/bin/pytest
```

To run the real models (needs a CUDA GPU for sensible speed: on a 4-core CPU, BiRefNet takes about 18 s a photo
and Florence-2 about 8 s, and all three models together need more than 15 GB of RAM):

```bash
.venv/bin/pip install -e '.[models]'
cp .env.example .env   # fill it in
set -a; . ./.env; set +a
.venv/bin/uvicorn dripd_ai.api:app --port 8000
```

## Deploy

```bash
docker build -t dripd-ai .
docker run --gpus all --env-file .env -v dripd-models:/models -p 8000:8000 dripd-ai
```

Put it behind HTTPS (Caddy or nginx) at the URL the app is built with (`AI_URL`). A 16-24 GB GPU holds all three
models.

After changing `taxonomy.py`, run `python -m dripd_ai.export_taxonomy` to update the app's copy.
