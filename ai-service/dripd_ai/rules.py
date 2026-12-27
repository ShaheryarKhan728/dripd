"""Hard outfit rules: an outfit that breaks any of these is never suggested.

Each check returns a list of human-readable problems (empty means fine). The
same checks run on outfits the user builds by hand, so the app can warn
("a dupatta goes with desi tops") without blocking them.
See docs/pairing-rules.md for the reasoning behind each rule.
"""

from __future__ import annotations

from collections import Counter
from collections.abc import Iterable, Sequence

from . import taxonomy as tx
from .schemas import Item, Modesty, Weather

Role = tx.Role

DESI_LONG_TOPS = {"kameez", "kurta", "kurti"}
DESI_TOPS = DESI_LONG_TOPS | {"short_kurti", "choli"}
DESI_TRAD_BOTTOMS = {"shalwar", "churidar", "desi_trouser", "dhoti_shalwar", "sharara", "gharara", "lehenga_skirt"}
WESTERN_BOTTOMS_FOR_FUSION = {"jeans", "baggy_jeans", "trousers", "chinos"}
SHIRTS = {"shirt", "office_shirt"}

# Which bottoms each top may go with. Tops not listed here are Western tops.
DESI_TOP_BOTTOMS: dict[str, set[str]] = {
    "kameez": {"shalwar", "churidar", "desi_trouser", "cigarette_pants", "dhoti_shalwar", "sharara", "gharara",
               "jeans", "trousers"},
    "kurta": {"shalwar", "churidar", "desi_trouser", "dhoti_shalwar", "jeans", "baggy_jeans", "trousers", "chinos"},
    "kurti": {"shalwar", "churidar", "desi_trouser", "cigarette_pants", "dhoti_shalwar", "sharara", "gharara",
              "jeans", "baggy_jeans", "trousers"},
    "short_kurti": {"cigarette_pants", "desi_trouser", "sharara", "gharara", "jeans", "baggy_jeans", "trousers",
                    "lehenga_skirt"},
    "choli": {"lehenga_skirt", "sharara", "gharara"},
}
# Bottoms a Western top never goes with.
WESTERN_TOP_FORBIDDEN_BOTTOMS = DESI_TRAD_BOTTOMS

# Layers: which tops (or one-pieces) each may go over. None means anything.
LAYER_OVER: dict[str, set[str] | None] = {
    "waistcoat": {"kurta", "kameez", "shirt", "office_shirt"},
    "prince_coat": {"kurta", "kameez"},
    "sherwani": {"kurta"},
    "blazer": {"shirt", "office_shirt", "t_shirt", "polo", "top", "blouse", "henley", "sweater", "kurta", "dress"},
    "chadar": DESI_TOPS | {"abaya"},
    "jacket": None,
    "coat": None,
    "cardigan": None,
    "shawl": None,
}
SHERWANI_BOTTOMS = {"churidar", "shalwar"}
SHERWANI_SHOES = {"khussa"}
PRINCE_COAT_BOTTOMS = {"churidar", "shalwar", "desi_trouser"}

DUPATTA_BASES = DESI_TOPS | {"anarkali", "maxi"}
# Shoes that do not go with traditional desi bottoms.
NOT_WITH_DESI_TRAD = {"trainers", "boots", "oxfords"}
# Formal Western shoes that look wrong with very casual pieces.
TIE_TOPS = {"shirt", "office_shirt"}
TOPI_TOPS = {"kurta", "kameez"}

WEATHER_LAYERS = {"coat", "jacket", "shawl", "chadar"}
FORMALITY_SPREAD = 1
FUSION_SPREAD = 2


def by_role(items: Iterable[Item]) -> dict[Role, list[Item]]:
    out: dict[Role, list[Item]] = {r: [] for r in Role}
    for it in items:
        out[it.role].append(it)
    return out


def is_fusion(items: Sequence[Item]) -> bool:
    """A desi top with a Western bottom, or desi shoes with Western clothes."""
    cats = {i.category for i in items}
    desi_top = bool(cats & DESI_TOPS)
    western_bottom = bool(cats & WESTERN_BOTTOMS_FOR_FUSION)
    return desi_top and western_bottom


def structure_problems(items: Sequence[Item]) -> list[str]:
    roles = by_role(items)
    problems: list[str] = []
    counts = Counter(i.role for i in items)
    if counts[Role.ONE_PIECE] > 1:
        problems.append("Pick one dress or one-piece, not two.")
    if counts[Role.ONE_PIECE] and (counts[Role.TOP] or counts[Role.BOTTOM]):
        # Allowed exception: none. A saree or abaya is the whole outfit.
        problems.append("A one-piece doesn't need a separate top or bottom.")
    if not counts[Role.ONE_PIECE]:
        if counts[Role.TOP] != 1:
            problems.append("An outfit needs exactly one top." if counts[Role.TOP] == 0 else "Pick one top.")
        if counts[Role.BOTTOM] != 1:
            problems.append("An outfit needs exactly one bottom." if counts[Role.BOTTOM] == 0 else "Pick one bottom.")
    if counts[Role.SHOES] > 1:
        problems.append("Pick one pair of shoes.")
    if counts[Role.DRAPE] > 2:
        problems.append("At most two drapes (for example a hijab and a dupatta).")
    drapes = Counter(i.category for i in roles[Role.DRAPE])
    if any(n > 1 for n in drapes.values()):
        problems.append("Two of the same drape.")
    layers = Counter(i.category for i in roles[Role.LAYER])
    if any(n > 1 for n in layers.values()):
        problems.append("Two of the same layer.")
    if layers["sherwani"] and layers["prince_coat"]:
        problems.append("A sherwani and a prince coat don't go together.")
    return problems


def pairing_problems(items: Sequence[Item]) -> list[str]:
    roles = by_role(items)
    problems: list[str] = []
    top = roles[Role.TOP][0] if len(roles[Role.TOP]) == 1 else None
    bottom = roles[Role.BOTTOM][0] if len(roles[Role.BOTTOM]) == 1 else None
    one_piece = roles[Role.ONE_PIECE][0] if len(roles[Role.ONE_PIECE]) == 1 else None
    base = top or one_piece
    cats = {i.category for i in items}

    if top and bottom:
        if top.category in DESI_TOP_BOTTOMS:
            if bottom.category not in DESI_TOP_BOTTOMS[top.category]:
                problems.append(f"A {top.cat.label.lower()} doesn't go with {bottom.cat.label.lower()}.")
        elif bottom.category in WESTERN_TOP_FORBIDDEN_BOTTOMS:
            problems.append(f"A {top.cat.label.lower()} doesn't go with {bottom.cat.label.lower()}.")

    for layer in roles[Role.LAYER]:
        allowed = LAYER_OVER.get(layer.category)
        if allowed is not None and (base is None or base.category not in allowed):
            under = base.cat.label.lower() if base else "nothing"
            problems.append(f"A {layer.cat.label.lower()} doesn't go over {under}.")
        if layer.category == "sherwani":
            if bottom is None or bottom.category not in SHERWANI_BOTTOMS:
                problems.append("A sherwani goes with churidar or shalwar.")
            for s in roles[Role.SHOES]:
                if s.category not in SHERWANI_SHOES:
                    problems.append("A sherwani goes with khussa.")
        if layer.category == "prince_coat" and (bottom is None or bottom.category not in PRINCE_COAT_BOTTOMS):
            problems.append("A prince coat goes with churidar, shalwar or a desi trouser.")

    for d in roles[Role.DRAPE]:
        if d.category == "dupatta" and (base is None or base.category not in DUPATTA_BASES):
            problems.append("A dupatta goes only with desi tops.")

    if bottom and bottom.category in DESI_TRAD_BOTTOMS:
        for s in roles[Role.SHOES]:
            if s.category in NOT_WITH_DESI_TRAD:
                problems.append(f"{s.cat.label} don't go with {bottom.cat.label.lower()}.")

    if "tie" in cats and not (top and top.category in TIE_TOPS):
        problems.append("A tie needs a shirt.")
    if "topi" in cats and not (top and top.category in TOPI_TOPS):
        problems.append("A topi goes with a kurta or kameez.")
    return problems


def formality_problems(items: Sequence[Item]) -> list[str]:
    # Shoes, extras and drapes vary more in real life, and a coat or shawl is
    # worn for the weather; judge the clothes underneath and dressy layers.
    core = [i for i in items if i.role in (Role.TOP, Role.BOTTOM, Role.ONE_PIECE)
            or (i.role == Role.LAYER and i.category not in WEATHER_LAYERS)]
    if len(core) < 2:
        return []
    levels = [i.level for i in core]
    spread = FUSION_SPREAD if is_fusion(items) else FORMALITY_SPREAD
    if max(levels) - min(levels) > spread:
        return ["These pieces are too far apart in how dressy they are."]
    return []


def modesty_problems(items: Sequence[Item], m: Modesty) -> list[str]:
    problems: list[str] = []
    min_idx = tx.SLEEVES.index(m.min_sleeve) if m.min_sleeve in tx.SLEEVES else 0
    roles = by_role(items)
    covering_layer = any(
        layer.sleeve and tx.SLEEVES.index(layer.sleeve) >= min_idx for layer in roles[Role.LAYER]
    )
    for it in roles[Role.TOP] + roles[Role.ONE_PIECE]:
        if it.sleeve and tx.SLEEVES.index(it.sleeve) < min_idx and not covering_layer:
            problems.append("Sleeves are shorter than your modesty setting.")
    cats = {i.category for i in items}
    if not m.allow_shorts and "shorts" in cats:
        problems.append("Shorts are turned off in your settings.")
    if m.dupatta == "never" and "dupatta" in cats:
        problems.append("Dupatta is turned off in your settings.")
    if m.dupatta == "always":
        base = (roles[Role.TOP] + roles[Role.ONE_PIECE])
        if base and base[0].category in (DUPATTA_BASES - {"choli"}) and "dupatta" not in cats:
            problems.append("Your settings ask for a dupatta with desi tops.")
    if m.hijab_always and "hijab" not in cats:
        problems.append("Your settings ask for a hijab.")
    return problems


def weather_problems(items: Sequence[Item], w: Weather | None) -> list[str]:
    if w is None:
        return []
    problems: list[str] = []
    feel = w.feel
    roles = by_role(items)
    if w.rainy:
        for it in items:
            if it.cat.trailing_hem:
                problems.append(f"Long hems drag in the rain: skip the {it.cat.label.lower()} today.")
            if it.fabric == "suede":
                problems.append("Suede and rain don't mix.")
    if feel >= 30:
        for it in items:
            if it.fabric in ("wool", "khaddar", "karandi", "velvet"):
                problems.append(f"Too hot for {it.fabric}.")
        # Sherwanis and prince coats are worn at summer weddings anyway.
        if any(layer.category in ("coat", "shawl", "chadar") for layer in roles[Role.LAYER]):
            problems.append("Too hot for a coat or shawl.")
    if feel <= 5:
        for it in roles[Role.TOP] + roles[Role.BOTTOM] + roles[Role.ONE_PIECE]:
            if it.fabric in ("lawn", "chiffon", "linen", "organza") and not roles[Role.LAYER]:
                problems.append(f"Too cold for {it.fabric} without a layer.")
        if "shorts" in {i.category for i in items}:
            problems.append("Too cold for shorts.")
    return problems


def all_problems(items: Sequence[Item], modesty: Modesty | None = None, weather: Weather | None = None) -> list[str]:
    problems = structure_problems(items)
    if problems:
        return problems
    problems += pairing_problems(items)
    problems += formality_problems(items)
    problems += modesty_problems(items, modesty or Modesty())
    problems += weather_problems(items, weather)
    # Keep first occurrence order, drop duplicates.
    return list(dict.fromkeys(problems))
