# Phase 0 test set

Phase 1 starts when the tagger gets the **category right at least 85% of the time in each of four slices**:
desi menswear, desi womenswear, Western menswear and Western womenswear. We test the models as they come and fix
weak categories with better prompt words, extra rules or, later, a small fine-tune on user corrections. Nothing
is trained per culture.

## What to collect: 1,000 photos

| Slice | Photos | Must include |
|---|---|---|
| Desi womenswear | 300 | Kameez (lawn, khaddar, chiffon, embroidered), kurti, short kurti, shalwar, churidar, cigarette pants, sharara, gharara, lehenga, dupatta, saree, anarkali, maxi, abaya, hijab, khussa |
| Desi menswear | 200 | Kurta (plain and embroidered), shalwar, churidar, waistcoat, prince coat, sherwani, shawl, chadar, Peshawari chappal, khussa, topi |
| Western womenswear | 250 | Tops, blouses, dresses, jumpsuits, skirts, jeans, trousers, cardigans, coats, heels, trainers |
| Western menswear | 250 | T-shirts, shirts, office shirts, polos, Henleys, chinos, jeans, dress pants, blazers, jackets, oxfords, loafers |

Across all slices, aim for about:
- **40% flat lays** on a bed or floor, **30% on a hanger** against a wall, **30% mirror selfies** in a full
  outfit (label every garment in those, with a box).
- Ordinary phone photos: indoor tube light, evening light, a busy background now and then. Not studio shots.
- People of several ages, and garments in many colours. At least 20 photos per category.

Only use photos you have the right to: your own, testers who agree in writing, or images under a licence that
allows this use. Crop or blur faces before they go into the set.

## Folder and manifest

```
testset/
  manifest.jsonl
  photos/0001.jpg
  photos/0002.jpg
```

One JSON object per line. `wardrobe` is `men` or `women`, `culture` is `desi` or `western`, `shot` is `flat_lay`,
`hanger` or `mirror_selfie`. For a mirror selfie set `"multi": true` and give each garment's box in pixels
(`[x0, y0, x1, y1]`); the eval measures how many the detector finds, then tags each labelled box.

```json
{"image": "photos/0001.jpg", "culture": "desi", "wardrobe": "women", "shot": "flat_lay", "garments": [{"labels": {"category": "kameez", "fabric": "lawn", "pattern": "floral", "embroidery": "light", "sleeve": "three_quarter", "colours": ["pink", "white"]}}]}
{"image": "photos/0002.jpg", "culture": "desi", "wardrobe": "men", "shot": "mirror_selfie", "multi": true, "garments": [{"box": [210, 180, 640, 900], "labels": {"category": "kurta", "colours": ["white"]}}, {"box": [250, 880, 610, 1500], "labels": {"category": "shalwar"}}, {"box": [180, 160, 680, 820], "labels": {"category": "waistcoat"}}]}
```

Only `category` is required; label the other fields where you're sure. `testset/manifest.example.jsonl` has these
lines to copy.

## Running it

On the GPU server (or any machine with the model extras):

```bash
cd ai-service
pip install -e '.[models]'
python -m dripd_ai.evaluate ../testset/manifest.jsonl --out ../reports/phase0
```

It writes `report.md` and `report.json`: category accuracy (top-1 and top-3) per slice and per shot type, every
field's accuracy, the categories under 85%, detector recall on mirror selfies, and the most common mix-ups (for
example kurta guessed as kameez). It exits non-zero until the gate passes, so it can run in CI.

## When a category is under 85%

1. Look at its mix-ups in the report. If it's confused with one neighbour (kurti and kameez), add a rule or merge
   the two in the UI's top-3 guesses.
2. Rewrite or add prompts for it in `taxonomy.py`: describe its shape, length and how it's worn.
3. Try Marqo FashionSigLIP (`DRIPD_CLIP_MODEL=Marqo/marqo-fashionSigLIP`, Apache 2.0) and compare reports.
4. Only then consider a small fine-tune on labelled photos and user corrections.
