"""Colour harmony scores between named colours.

Explainable rules rather than a learned model: neutrals go with anything,
same-family and neighbouring hues go together, and opposite hues work in small
doses. Returns 0 (clash) to 1 (safe).
"""

from __future__ import annotations

from itertools import combinations

NEUTRALS = {"black", "white", "off_white", "grey", "navy", "beige", "camel", "brown", "silver", "gold"}

# Hue angle (degrees) for chromatic colours.
HUE = {
    "red": 0, "maroon": 350, "pink": 340, "magenta": 315, "purple": 280, "lilac": 270,
    "blue": 220, "light_blue": 205, "teal": 180, "mint": 150, "green": 120, "olive": 80,
    "yellow": 55, "mustard": 45, "orange": 28, "peach": 22,
}


def _hue_gap(a: str, b: str) -> float:
    d = abs(HUE[a] - HUE[b]) % 360
    return min(d, 360 - d)


def pair_score(a: str, b: str) -> float:
    if a == b:
        return 0.9
    if a in NEUTRALS or b in NEUTRALS:
        return 1.0
    if a not in HUE or b not in HUE:
        return 0.6
    gap = _hue_gap(a, b)
    if gap <= 40:  # analogous
        return 0.85
    if 150 <= gap <= 210:  # complementary
        return 0.65
    if 100 <= gap < 150:  # split / triadic
        return 0.5
    return 0.35


def outfit_score(colour_sets: list[list[str]]) -> float:
    """Average pairwise score between each piece's main colour."""
    mains = [cs[0] for cs in colour_sets if cs]
    if len(mains) < 2:
        return 0.8
    pairs = list(combinations(mains, 2))
    chromatic = {c for c in mains if c not in NEUTRALS}
    score = sum(pair_score(a, b) for a, b in pairs) / len(pairs)
    # More than three loud colours rarely works.
    if len(chromatic) > 3:
        score *= 0.7
    return score
