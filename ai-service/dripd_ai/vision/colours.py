"""Garment colours from the cut-out's pixels, not from the model.

Pixel colours are more reliable than CLIP for "which colour is this": take the
opaque pixels, cluster them, map each cluster to the nearest named colour in
CIELAB space, and rank by share of the garment.
"""

from __future__ import annotations

import numpy as np
from PIL import Image

# Reference sRGB values for the tag-set colours.
PALETTE: dict[str, tuple[int, int, int]] = {
    "black": (20, 20, 22), "white": (245, 245, 245), "off_white": (236, 228, 212), "grey": (128, 128, 128),
    "navy": (28, 36, 72), "blue": (40, 90, 190), "light_blue": (150, 195, 230), "teal": (0, 128, 128),
    "green": (40, 140, 60), "olive": (110, 115, 50), "mint": (170, 225, 195), "yellow": (240, 215, 50),
    "mustard": (205, 160, 40), "orange": (240, 130, 40), "peach": (245, 185, 150), "red": (200, 30, 40),
    "maroon": (115, 25, 40), "pink": (240, 160, 190), "magenta": (200, 40, 140), "purple": (110, 50, 140),
    "lilac": (195, 165, 215), "brown": (110, 70, 40), "beige": (215, 195, 160), "camel": (190, 145, 95),
    "gold": (200, 165, 70), "silver": (190, 190, 195),
}


def _srgb_to_lab(rgb: np.ndarray) -> np.ndarray:
    c = rgb.astype(np.float64) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    L = 116 * f[..., 1] - 16
    a = 500 * (f[..., 0] - f[..., 1])
    b = 200 * (f[..., 1] - f[..., 2])
    return np.stack([L, a, b], axis=-1)


_NAMES = list(PALETTE)
_PAL_LAB = _srgb_to_lab(np.array([PALETTE[n] for n in _NAMES]))


def _kmeans(x: np.ndarray, k: int, iters: int = 12, seed: int = 0) -> tuple[np.ndarray, np.ndarray]:
    rng = np.random.default_rng(seed)
    k = min(k, len(x))
    centres = x[rng.choice(len(x), size=k, replace=False)]
    labels = np.zeros(len(x), dtype=int)
    for _ in range(iters):
        d = ((x[:, None, :] - centres[None, :, :]) ** 2).sum(-1)
        labels = d.argmin(1)
        for j in range(k):
            pts = x[labels == j]
            if len(pts):
                centres[j] = pts.mean(0)
    return centres, labels


def garment_colours(img: Image.Image, top_n: int = 3, min_share: float = 0.08) -> list[tuple[str, float]]:
    """Return up to `top_n` (colour, share) pairs, largest share first."""
    rgba = np.asarray(img.convert("RGBA"))
    px = rgba[..., :3][rgba[..., 3] > 128]
    if len(px) == 0:
        return []
    if len(px) > 6000:
        px = px[np.random.default_rng(0).choice(len(px), 6000, replace=False)]
    lab = _srgb_to_lab(px)
    centres, labels = _kmeans(lab, k=5)
    shares: dict[str, float] = {}
    for j, c in enumerate(centres):
        share = float((labels == j).mean())
        if share == 0:
            continue
        name = _NAMES[int(((_PAL_LAB - c) ** 2).sum(-1).argmin())]
        shares[name] = shares.get(name, 0.0) + share
    ranked = sorted(shares.items(), key=lambda kv: kv[1], reverse=True)
    return [(n, round(s, 3)) for n, s in ranked if s >= min_share][:top_n]
