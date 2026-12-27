# Outfit rules

The outfit engine (`ai-service/dripd_ai/engine.py`) never suggests an outfit that breaks a hard rule below. The
same checks run on outfits people build by hand (`/v1/outfits/validate`), where they show as warnings and don't
block saving. The code is in `ai-service/dripd_ai/rules.py`; each rule has a test in `tests/test_rules.py`.

## Structure

- An outfit is either one one-piece (dress, jumpsuit, saree, anarkali, maxi, abaya) or exactly one top and one
  bottom. Never a one-piece plus a top or bottom.
- At most one pair of shoes, two drapes (a hijab and a dupatta, say) and one of each layer.
- A sherwani and a prince coat never go together.

## Pairing

| Top | Goes with |
|---|---|
| Kameez | Shalwar, churidar, desi trouser, cigarette pants, dhoti shalwar, sharara, gharara, jeans, trousers |
| Kurta | Shalwar, churidar, desi trouser, dhoti shalwar, jeans, baggy jeans, trousers, chinos |
| Kurti | As kameez, plus baggy jeans |
| Short kurti | Cigarette pants, desi trouser, sharara, gharara, jeans, baggy jeans, trousers, lehenga skirt |
| Choli | Lehenga skirt, sharara, gharara |
| Any Western top | Any bottom except shalwar, churidar, desi trouser, dhoti shalwar, sharara, gharara, lehenga skirt |

| Layer | Goes over |
|---|---|
| Waistcoat | Kurta, kameez, shirt, office shirt |
| Prince coat | Kurta or kameez, with churidar, shalwar or desi trouser |
| Sherwani | Kurta, with churidar or shalwar, and khussa if shoes are worn |
| Blazer | Western tops, a dress, or a kurta |
| Chadar | Desi tops and abayas |
| Coat, jacket, cardigan, shawl | Anything |

- A dupatta goes only with a kameez, kurta, kurti, short kurti, choli, anarkali or maxi.
- Trainers, boots and oxfords don't go with shalwar, churidar, desi trouser, dhoti shalwar, sharara, gharara or a
  lehenga.
- A tie needs a shirt; a topi needs a kurta or kameez.

## Formality

Each item has a formality from 1 (home) to 5 (formal): the user's value, else the category default, plus one for
heavy embroidery. The clothes in an outfit (tops, bottoms, one-pieces and dressy layers; not shoes, drapes, extras
or weather layers such as coats and shawls) may be at most **one step** apart. **Fusion** outfits, a desi top with
jeans, trousers or chinos, may be two steps apart: a kurta (3) with jeans (1) is fine.

Each dress code and occasion has a target band (`taxonomy.py`): office 3-4, university 1-3, Jummah 2-4, mehndi
3-4, baraat 5, walima 4-5, and so on. Outfits outside the band score lower; they aren't banned, because people's
closets vary.

## Modesty settings

Set by the user in onboarding and settings; the engine hides anything outside them.

- **Shortest sleeves**: sleeveless, short, elbow, three-quarter or full. A top with shorter sleeves is allowed only
  under a layer whose sleeves are long enough.
- **Dupatta**: always (every kameez, kurti or anarkali outfit includes one), when it suits (added on dressier days
  or when it's part of the set), or never.
- **No shorts.**
- **Hijab always.**

## Weather

| When | Rule |
|---|---|
| Rain (0.5 mm or more in the daytime hours) | No sharara, gharara, lehenga, saree, anarkali or maxi (hems drag); no suede |
| Feels 30°C or more | No wool, khaddar, karandi or velvet; no coat, shawl or chadar (sherwanis and prince coats are allowed: summer weddings) |
| Feels 5°C or less | Lawn, chiffon, linen or organza only with a layer; no shorts |
| Feels under 16°C, or rain with wind over 8 m/s | A layer is added when the closet has one |
| Feels under 8°C, or rain under 14°C | The layer is a coat, jacket, shawl or chadar |

"Feels" is the apparent temperature from MET Norway's temperature, humidity and wind (Steadman's formula), averaged
over 08:00-20:00 local time. Seasons follow the weather, not the calendar, so Australia's summer Christmas and
Pakistan's northern winters need no special case. Fabric seasons (lawn for summer and monsoon, khaddar for winter)
are in `FABRIC_SEASONS`.

## Repeats and sets

- **Laundry**: items marked "in the wash" are never suggested.
- **Repeat rule**: a top, bottom or one-piece worn in the last N days (default 3, set by the user) isn't
  suggested. Shoes, layers, drapes and extras may repeat.
- **Same guests**: a piece worn in an outfit of formality 4 or more to an event series (a wedding's dholki,
  mehndi, baraat and walima) isn't suggested to another event of the same series.
- **Sets first**: a top and bottom bought as one set are built first and score a bonus; a dupatta from the same
  set is added outright.

## Scoring (soft)

Outfits that pass every rule are ranked by: fit to the day's formality band, colour harmony (neutrals with
anything, same or neighbouring hues, complementary hues in moderation), style similarity of the FashionCLIP
embeddings, how long since the pieces were worn, how well the fabrics suit today's season, past likes (every "Wear
this" counts as a like), the set bonus, and a desi bonus on desi occasions (Eid, mehndi, Jummah and so on). The
top outfit and two alternatives that differ in at least one main piece are returned.
