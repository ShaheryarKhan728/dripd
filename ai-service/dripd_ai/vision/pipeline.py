"""Photo in, tagged garment cut-outs out."""

from __future__ import annotations

import base64
import io
from dataclasses import dataclass

import numpy as np
from PIL import Image, ImageOps

from .. import taxonomy as tx
from ..schemas import AnalyzeResponse, GarmentResult, TagGuess
from .colours import garment_colours
from .models import BackgroundRemover, GarmentDetector, Tagger

MAX_SIDE = 1600
TOP_K = 3

# Coarse phrases for finding garments in a mirror selfie. Fine category comes
# from the tagger afterwards, on each crop.
DETECT_PHRASES = [
    "shirt", "tunic", "trousers", "skirt", "dress", "scarf", "jacket", "coat", "shoes",
]

ATTRIBUTE_PROMPTS: dict[str, dict[str, list[str]]] = {
    "pattern": {
        "solid": ["a plain solid colour garment"],
        "striped": ["a striped garment"],
        "checked": ["a checked or plaid garment"],
        "floral": ["a floral print garment"],
        "printed": ["a garment with an all-over print"],
        "paisley": ["a paisley print garment"],
        "geometric": ["a geometric print garment"],
        "polka_dot": ["a polka dot garment"],
        "animal_print": ["an animal print garment, leopard or zebra"],
        "embroidered_motif": ["a garment with embroidered motifs"],
        "block_print": ["a hand block printed garment"],
        "tie_dye": ["a tie dye garment"],
    },
    "fabric": {
        "lawn": ["a garment made of fine lightweight lawn cotton"],
        "cotton": ["a cotton garment"],
        "khaddar": ["a garment made of coarse thick khaddar handloom fabric"],
        "karandi": ["a garment made of karandi, a thick textured winter fabric"],
        "linen": ["a linen garment"],
        "chiffon": ["a sheer chiffon garment"],
        "silk": ["a shiny silk garment"],
        "velvet": ["a velvet garment"],
        "denim": ["a denim garment"],
        "wool": ["a wool knit garment"],
        "jersey": ["a stretchy jersey knit garment"],
        "polyester": ["a synthetic polyester garment"],
        "leather": ["a leather item"],
        "suede": ["a suede item"],
        "organza": ["a stiff sheer organza garment"],
        "net": ["a garment made of net fabric"],
    },
    "embroidery": {
        "none": ["a garment with no embroidery"],
        "light": ["a garment with light embroidery on the neckline"],
        "heavy": ["a heavily embroidered garment with zari and sequins"],
    },
    "sleeve": {
        "sleeveless": ["a sleeveless garment"],
        "short": ["a garment with short sleeves"],
        "elbow": ["a garment with elbow length sleeves"],
        "three_quarter": ["a garment with three quarter sleeves"],
        "full": ["a garment with full length sleeves"],
    },
}

# Sleeve and fabric make no sense for some roles.
SKIP_FOR_ROLE = {
    tx.Role.SHOES: {"sleeve", "embroidery"},
    tx.Role.BOTTOM: {"sleeve"},
    tx.Role.DRAPE: {"sleeve"},
    tx.Role.EXTRA: {"sleeve", "fabric", "pattern", "embroidery"},
}


def _category_prompts() -> dict[str, list[str]]:
    return {c.id: [f"a photo of {p}" for p in c.prompts] for c in tx.CATEGORIES}


def _softmax(x: np.ndarray, t: float = 100.0) -> np.ndarray:
    z = x * t
    z = z - z.max()
    e = np.exp(z)
    return e / e.sum()


def _rank(image_vec: np.ndarray, tagger: Tagger, options: dict[str, list[str]], k: int = TOP_K) -> list[TagGuess]:
    labels = list(options)
    flat = [p for lab in labels for p in options[lab]]
    vecs = np.array(tagger.embed_texts(flat))
    sims, i = [], 0
    for lab in labels:
        n = len(options[lab])
        sims.append(float((vecs[i : i + n] @ image_vec).mean()))
        i += n
    probs = _softmax(np.array(sims))
    order = np.argsort(-probs)[:k]
    return [TagGuess(value=labels[j], score=round(float(probs[j]), 4)) for j in order]


def load_image(data: bytes) -> Image.Image:
    img = Image.open(io.BytesIO(data))
    img = ImageOps.exif_transpose(img)  # phone photos are often rotated in EXIF
    img.thumbnail((MAX_SIDE, MAX_SIDE))
    return img.convert("RGB")


def _png_b64(img: Image.Image) -> str:
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return base64.b64encode(buf.getvalue()).decode()


def _crop_alpha(img: Image.Image) -> Image.Image:
    bbox = img.getchannel("A").getbbox() if img.mode == "RGBA" else None
    return img.crop(bbox) if bbox else img


def _iou(a, b) -> float:
    x0, y0 = max(a[0], b[0]), max(a[1], b[1])
    x1, y1 = min(a[2], b[2]), min(a[3], b[3])
    inter = max(0, x1 - x0) * max(0, y1 - y0)
    union = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter
    return inter / union if union else 0.0


@dataclass
class Pipeline:
    remover: BackgroundRemover
    tagger: Tagger
    detector: GarmentDetector | None = None

    def tag(self, cutout: Image.Image) -> tuple[dict[str, list[TagGuess]], list[float]]:
        flat = Image.new("RGB", cutout.size, (255, 255, 255))
        flat.paste(cutout, mask=cutout.getchannel("A") if cutout.mode == "RGBA" else None)
        vec = np.array(self.tagger.embed_image(flat))
        guesses: dict[str, list[TagGuess]] = {"category": _rank(vec, self.tagger, _category_prompts())}
        role = tx.CATEGORY_BY_ID[guesses["category"][0].value].role
        for field, opts in ATTRIBUTE_PROMPTS.items():
            if field in SKIP_FOR_ROLE.get(role, set()):
                continue
            guesses[field] = _rank(vec, self.tagger, opts)
        guesses["colours"] = [TagGuess(value=c, score=s) for c, s in garment_colours(cutout)]
        top_fabric = guesses.get("fabric", [None])[0]
        if top_fabric is not None:
            guesses["seasons"] = [
                TagGuess(value=s, score=top_fabric.score) for s in tx.FABRIC_SEASONS.get(top_fabric.value, ())
            ]
        cat = tx.CATEGORY_BY_ID[guesses["category"][0].value]
        level = cat.default_formality
        emb = guesses.get("embroidery")
        if emb and emb[0].value == "heavy":
            level = min(5, level + 1)
        guesses["formality"] = [TagGuess(value=str(level), score=guesses["category"][0].score)]
        return guesses, vec.tolist()

    def boxes(self, img: Image.Image) -> list[tuple[float, float, float, float]]:
        if self.detector is None:
            return []
        found = self.detector.detect(img, DETECT_PHRASES)
        kept: list[tuple[float, float, float, float]] = []
        min_area = 0.01 * img.width * img.height
        for _, box in sorted(found, key=lambda f: -(f[1][2] - f[1][0]) * (f[1][3] - f[1][1])):
            if (box[2] - box[0]) * (box[3] - box[1]) < min_area:
                continue
            if all(_iou(box, k) < 0.6 for k in kept):
                kept.append(box)
        return kept

    def analyze(self, data: bytes, multi: bool = False) -> AnalyzeResponse:
        img = load_image(data)
        regions: list[tuple[float, float, float, float] | None] = self.boxes(img) if multi else []
        if not regions:
            regions = [None]
        garments = []
        for box in regions:
            src = img
            if box is not None:
                pad = 0.04 * max(img.size)
                src = img.crop(
                    (max(0, box[0] - pad), max(0, box[1] - pad),
                     min(img.width, box[2] + pad), min(img.height, box[3] + pad))
                )
            cut = _crop_alpha(self.remover.remove(src).convert("RGBA"))
            guesses, vec = self.tag(cut)
            garments.append(
                GarmentResult(
                    box=list(box) if box else None, cutout_png_b64=_png_b64(cut), guesses=guesses, embedding=vec
                )
            )
        versions = {"background": self.remover.name, "tagger": self.tagger.name}
        if multi and self.detector is not None:
            versions["detector"] = self.detector.name
        return AnalyzeResponse(garments=garments, model_versions=versions)
