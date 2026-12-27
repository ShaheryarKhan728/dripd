"""The outfit engine: build candidates, drop rule-breakers, score the rest.

1. Filter the closet: clean items only, nothing worn too recently, nothing the
   modesty settings hide, formal pieces not repeated to the same event group.
2. Build bases: every valid top+bottom pair and every one-piece. Sets bought
   together are built first and get a bonus.
3. Dress each base greedily: best layer if the weather needs one, a dupatta or
   hijab when the settings call for one, the best shoes.
4. Drop anything `rules.all_problems` rejects, score the rest, return the best
   with distinct alternatives.
"""

from __future__ import annotations

import math
from collections import defaultdict
from collections.abc import Sequence

from . import colour_harmony, rules
from . import taxonomy as tx
from .schemas import Item, OutfitSuggestion, SuggestRequest, SuggestResponse, Weather

Role = tx.Role

REPEAT_ROLES = {Role.TOP, Role.BOTTOM, Role.ONE_PIECE}
MAX_BASES = 400


def target_band(req: SuggestRequest) -> tuple[int, int]:
    if req.occasion and req.occasion in tx.OCCASION_FORMALITY:
        return tx.OCCASION_FORMALITY[req.occasion]
    return tx.DRESS_CODES.get(req.dress_code, (1, 3))


def needs_layer(w: Weather | None) -> bool:
    return w is not None and (w.feel < 16 or (w.rainy and w.wind_ms > 8))


def needs_coat(w: Weather | None) -> bool:
    return w is not None and (w.feel < 8 or (w.rainy and w.feel < 14))


def _season_for(w: Weather | None) -> str | None:
    if w is None:
        return None
    if w.rainy and w.feel >= 24:
        return "monsoon"
    if w.feel >= 26:
        return "summer"
    if w.feel <= 14:
        return "winter"
    return "spring_autumn"


def _available(req: SuggestRequest) -> tuple[list[Item], dict[str, int]]:
    """Clean items, minus recent repeats; also returns days since each item was last worn."""
    last_worn: dict[str, int] = {}
    banned_formal: set[str] = set()
    for rec in req.history:
        days = (req.on - rec.worn_on).days
        if days < 0:
            continue
        for iid in rec.item_ids:
            last_worn[iid] = min(days, last_worn.get(iid, 10_000))
        if req.event_group and rec.event_group == req.event_group and (rec.formality or 0) >= 4:
            banned_formal.update(rec.item_ids)

    out = []
    for it in req.items:
        if it.status != "clean":
            continue
        if it.role in REPEAT_ROLES:
            if last_worn.get(it.id, 10_000) < req.repeat_days:
                continue
            if it.id in banned_formal:
                continue
        out.append(it)
    return out, last_worn


def _liked_items(req: SuggestRequest) -> tuple[set[str], set[str]]:
    liked, disliked = set(), set()
    for rec in req.history:
        if rec.liked is True:
            liked.update(rec.item_ids)
        elif rec.liked is False:
            disliked.update(rec.item_ids)
    return liked, disliked


def _cos(a: list[float] | None, b: list[float] | None) -> float | None:
    if not a or not b or len(a) != len(b):
        return None
    dot = sum(x * y for x, y in zip(a, b, strict=True))
    na = math.sqrt(sum(x * x for x in a))
    nb = math.sqrt(sum(y * y for y in b))
    if na == 0 or nb == 0:
        return None
    return dot / (na * nb)


def _bases(pool: dict[Role, list[Item]]) -> list[list[Item]]:
    bases: list[list[Item]] = []
    for t in pool[Role.TOP]:
        for b in pool[Role.BOTTOM]:
            combo = [t, b]
            if not rules.pairing_problems(combo):
                bases.append(combo)
    for op in pool[Role.ONE_PIECE]:
        bases.append([op])
    # Sets first: they are what the user bought to wear together.
    bases.sort(key=lambda c: 0 if _is_set(c) else 1)
    return bases[:MAX_BASES] if len(bases) > MAX_BASES else bases


def _is_set(items: Sequence[Item]) -> bool:
    ids = [i.set_id for i in items if i.role in (Role.TOP, Role.BOTTOM)]
    return len(ids) == 2 and ids[0] is not None and ids[0] == ids[1]


class _Scorer:
    def __init__(self, req: SuggestRequest, last_worn: dict[str, int]):
        self.req = req
        self.band = target_band(req)
        self.last_worn = last_worn
        self.liked, self.disliked = _liked_items(req)
        self.season = _season_for(req.weather)
        occ = req.occasion or req.dress_code
        self.desi_lean = occ in tx.DESI_OCCASIONS

    def score(self, items: Sequence[Item]) -> tuple[float, list[str]]:
        reasons: list[str] = []
        lo, hi = self.band
        core = [i for i in items if i.role in (Role.TOP, Role.BOTTOM, Role.ONE_PIECE, Role.LAYER)]
        levels = [i.level for i in core]
        avg = sum(levels) / len(levels)
        if lo <= avg <= hi:
            f = 1.0
        else:
            f = max(0.0, 1 - min(abs(avg - lo), abs(avg - hi)) / 2)
        if f >= 1:
            reasons.append("Right level of dressy for the day")

        colour = colour_harmony.outfit_score([i.colours for i in items if i.colours])
        if colour >= 0.85:
            reasons.append("Colours work together")

        sims = [
            s for a, b in _pairs(core) if (s := _cos(a.embedding, b.embedding)) is not None
        ]
        style = (sum(sims) / len(sims) + 1) / 2 if sims else 0.5

        days = [self.last_worn.get(i.id, 30) for i in core]
        fresh = min(1.0, (sum(min(d, 30) for d in days) / len(days)) / 14)
        if fresh >= 1:
            reasons.append("Not worn lately")

        season = 0.5
        if self.season:
            season = sum(1 for i in core if self.season in i.effective_seasons) / len(core)
            if season >= 0.99:
                reasons.append("Fabrics suit the weather")

        like = 0.5
        ids = {i.id for i in items}
        if ids & self.liked:
            like += 0.3
        if ids & self.disliked:
            like -= 0.3

        set_bonus = 0.25 if _is_set(items) else 0.0
        if set_bonus:
            reasons.insert(0, "Worn as the set you bought")

        culture = 0.0
        if self.desi_lean:
            base = next((i for i in items if i.role in (Role.TOP, Role.ONE_PIECE)), None)
            if base is not None and base.cat.culture == tx.Culture.DESI:
                culture = 0.2

        total = (
            2.0 * f + 1.2 * colour + 0.6 * style + 0.8 * fresh + 1.0 * season + 0.6 * like
            + set_bonus + culture
        )
        return round(total, 4), reasons


def _pairs(items: Sequence[Item]):
    for i in range(len(items)):
        for j in range(i + 1, len(items)):
            yield items[i], items[j]


def _best_addition(base: list[Item], options: list[Item], scorer: _Scorer, req: SuggestRequest) -> Item | None:
    best, best_score = None, -1.0
    for opt in options:
        combo = base + [opt]
        if rules.all_problems(combo, req.modesty, req.weather):
            continue
        s, _ = scorer.score(combo)
        if s > best_score:
            best, best_score = opt, s
    return best


def _dress(base: list[Item], pool: dict[Role, list[Item]], scorer: _Scorer, req: SuggestRequest) -> list[Item]:
    outfit = list(base)
    w = req.weather
    m = req.modesty

    # Drapes the settings require come first: other choices must fit around them.
    if m.hijab_always:
        hijab = _best_addition(outfit, [d for d in pool[Role.DRAPE] if d.category == "hijab"], scorer, req) \
            or next((d for d in pool[Role.DRAPE] if d.category == "hijab"), None)
        if hijab:
            outfit.append(hijab)
    top = next((i for i in outfit if i.role in (Role.TOP, Role.ONE_PIECE)), None)
    if top and top.category in rules.DUPATTA_BASES - {"choli"} and m.dupatta != "never":
        dupattas = [d for d in pool[Role.DRAPE] if d.category == "dupatta"]
        # A dupatta from the same set wins outright.
        same_set = [d for d in dupattas if d.set_id and d.set_id == top.set_id]
        pick = same_set[0] if same_set else _best_addition(outfit, dupattas, scorer, req)
        if pick and (m.dupatta == "always" or same_set or top.level >= 3):
            outfit.append(pick)

    if needs_layer(w):
        layers = pool[Role.LAYER]
        if needs_coat(w):
            warm = [layer for layer in layers if layer.category in ("coat", "shawl", "chadar", "jacket")]
            layers = warm or layers
        layer = _best_addition(outfit, layers, scorer, req)
        if layer:
            outfit.append(layer)
    elif scorer.band[0] >= 4:
        # Formal days: a waistcoat, sherwani or blazer finishes the outfit.
        formal_layers = [layer for layer in pool[Role.LAYER]
                         if layer.category in ("waistcoat", "prince_coat", "sherwani", "blazer")]
        layer = _best_addition(outfit, formal_layers, scorer, req)
        if layer:
            outfit.append(layer)

    shoes = _best_addition(outfit, pool[Role.SHOES], scorer, req)
    if shoes:
        outfit.append(shoes)
    return outfit


def suggest(req: SuggestRequest) -> SuggestResponse:
    items, last_worn = _available(req)
    pool: dict[Role, list[Item]] = defaultdict(list)
    for it in items:
        # Shorts and a turned-off dupatta are out up front. Sleeve length is
        # judged on the whole outfit, because a layer can cover it.
        if not req.modesty.allow_shorts and it.category == "shorts":
            continue
        if req.modesty.dupatta == "never" and it.category == "dupatta":
            continue
        pool[it.role].append(it)

    if not pool[Role.ONE_PIECE] and (not pool[Role.TOP] or not pool[Role.BOTTOM]):
        missing = "a top" if not pool[Role.TOP] else "a bottom"
        return SuggestResponse(outfits=[], empty_reason=f"No clean {missing} available. Add one or mark laundry done.")

    scorer = _Scorer(req, last_worn)
    scored: list[tuple[float, list[Item], list[str]]] = []
    for base in _bases(pool):
        outfit = _dress(base, pool, scorer, req)
        if rules.all_problems(outfit, req.modesty, req.weather):
            continue
        s, reasons = scorer.score(outfit)
        scored.append((s, outfit, reasons))

    if not scored:
        return SuggestResponse(outfits=[], empty_reason="Nothing in the closet fits today's rules and weather.")

    scored.sort(key=lambda x: x[0], reverse=True)
    picked: list[tuple[float, list[Item], list[str]]] = []
    used_core: list[set[str]] = []
    for s, outfit, reasons in scored:
        core = {i.id for i in outfit if i.role in REPEAT_ROLES}
        # Alternatives must change the top, bottom or one-piece, not just shoes.
        if core in used_core:
            continue
        picked.append((s, outfit, reasons))
        used_core.append(core)
        if len(picked) >= req.count:
            break

    return SuggestResponse(
        outfits=[
            OutfitSuggestion(item_ids=[i.id for i in o], score=s, reasons=r, notes=_notes(o, req.weather))
            for s, o, r in picked
        ]
    )


def _notes(outfit: Sequence[Item], w: Weather | None) -> list[str]:
    notes = []
    if w is None:
        return notes
    if w.rainy:
        notes.append("Rain likely: take an umbrella.")
    if w.feel >= 35:
        notes.append("Very hot: light colours and loose fits help.")
    if w.wind_ms >= 10:
        notes.append("Windy: pin the dupatta or scarf.")
    return notes

