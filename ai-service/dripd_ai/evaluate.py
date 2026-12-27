"""Phase 0 gate: measure tag accuracy on the labelled test set.

    python -m dripd_ai.evaluate testset/manifest.jsonl --out reports/

The manifest format is in docs/test-set.md. Each line is one photo with one or
more labelled garments. For each garment we crop its box (or use the whole
photo), run the cut-out and tagger, and compare with the labels. Photos marked
`multi` also measure how many labelled garments the detector found.

The gate: category top-1 accuracy of at least 85% in every slice of
culture (desi, western) x wardrobe (men, women).
"""

from __future__ import annotations

import argparse
import json
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

from .vision.pipeline import Pipeline, _crop_alpha, _iou, load_image

GATE = 0.85
FIELDS = ("category", "pattern", "fabric", "embroidery", "sleeve", "colours")


@dataclass
class Tally:
    n: int = 0
    top1: int = 0
    top3: int = 0

    def add(self, hit1: bool, hit3: bool):
        self.n += 1
        self.top1 += hit1
        self.top3 += hit3

    def as_dict(self):
        return {
            "n": self.n,
            "top1": round(self.top1 / self.n, 4) if self.n else None,
            "top3": round(self.top3 / self.n, 4) if self.n else None,
        }


@dataclass
class Report:
    by_field: dict[str, Tally] = field(default_factory=lambda: defaultdict(Tally))
    by_slice: dict[str, Tally] = field(default_factory=lambda: defaultdict(Tally))
    by_category: dict[str, Tally] = field(default_factory=lambda: defaultdict(Tally))
    by_shot: dict[str, Tally] = field(default_factory=lambda: defaultdict(Tally))
    confusions: dict[str, dict[str, int]] = field(default_factory=lambda: defaultdict(lambda: defaultdict(int)))
    detection: Tally = field(default_factory=Tally)
    errors: list[str] = field(default_factory=list)

    def gate(self) -> tuple[bool, list[str]]:
        failing = [
            s for s, t in self.by_slice.items() if t.n and t.top1 / t.n < GATE
        ]
        expected = {f"{c}/{w}" for c in ("desi", "western") for w in ("men", "women")}
        missing = sorted(expected - {s for s, t in self.by_slice.items() if t.n})
        return (not failing and not missing), failing + [f"{m} (no photos)" for m in missing]

    def as_dict(self):
        ok, failing = self.gate()
        return {
            "gate": {"threshold": GATE, "passed": ok, "failing_slices": failing},
            "fields": {k: v.as_dict() for k, v in sorted(self.by_field.items())},
            "slices": {k: v.as_dict() for k, v in sorted(self.by_slice.items())},
            "shots": {k: v.as_dict() for k, v in sorted(self.by_shot.items())},
            "categories": {k: v.as_dict() for k, v in sorted(self.by_category.items())},
            "detection_recall": self.detection.as_dict()["top1"],
            "top_confusions": _top_confusions(self.confusions),
            "errors": self.errors[:50],
        }


def _top_confusions(conf, n=20):
    rows = [(truth, guess, c) for truth, d in conf.items() for guess, c in d.items()]
    rows.sort(key=lambda r: -r[2])
    return [{"label": t, "guessed": g, "count": c} for t, g, c in rows[:n]]


def _hits(truth, guesses: list) -> tuple[bool, bool]:
    values = [g.value for g in guesses]
    if isinstance(truth, list):  # colours: the main colour must be in the guesses
        main = truth[0] if truth else None
        return (bool(values) and values[0] == main), main in values[:3]
    return (bool(values) and values[0] == truth), truth in values[:3]


def evaluate(manifest: Path, pipeline: Pipeline) -> Report:
    rep = Report()
    root = manifest.parent
    for lineno, line in enumerate(manifest.read_text().splitlines(), 1):
        if not line.strip():
            continue
        row = json.loads(line)
        try:
            img = load_image((root / row["image"]).read_bytes())
        except OSError as e:
            rep.errors.append(f"line {lineno}: {e}")
            continue
        if row.get("multi") and pipeline.detector is not None:
            found = pipeline.boxes(img)
            for g in row["garments"]:
                if g.get("box"):
                    rep.detection.add(any(_iou(g["box"], f) >= 0.5 for f in found), False)
        for g in row["garments"]:
            src = img.crop(tuple(g["box"])) if g.get("box") else img
            cut = _crop_alpha(pipeline.remover.remove(src).convert("RGBA"))
            guesses, _ = pipeline.tag(cut)
            labels = g["labels"]
            slice_key = f"{row['culture']}/{row['wardrobe']}"
            for f in FIELDS:
                if f not in labels or f not in guesses:
                    continue
                h1, h3 = _hits(labels[f], guesses[f])
                rep.by_field[f].add(h1, h3)
                if f == "category":
                    rep.by_slice[slice_key].add(h1, h3)
                    rep.by_category[labels[f]].add(h1, h3)
                    rep.by_shot[row.get("shot", "unknown")].add(h1, h3)
                    if not h1:
                        rep.confusions[labels[f]][guesses[f][0].value] += 1
    return rep


def to_markdown(d: dict) -> str:
    out = ["# Phase 0 tagging report", ""]
    g = d["gate"]
    out.append(f"**Gate ({int(g['threshold'] * 100)}% category top-1 in every slice): "
               f"{'PASSED' if g['passed'] else 'NOT PASSED'}**")
    if g["failing_slices"]:
        out.append("")
        out.append("Failing: " + ", ".join(g["failing_slices"]))

    def table(title, rows):
        out.extend(["", f"## {title}", "", "| | n | top-1 | top-3 |", "|---|---|---|---|"])
        for k, v in rows.items():
            t1 = f"{v['top1']:.0%}" if v["top1"] is not None else "-"
            t3 = f"{v['top3']:.0%}" if v["top3"] is not None else "-"
            out.append(f"| {k} | {v['n']} | {t1} | {t3} |")

    table("Category by slice", d["slices"])
    table("By field", d["fields"])
    table("Category by shot type", d["shots"])
    weak = {k: v for k, v in d["categories"].items() if v["top1"] is not None and v["top1"] < GATE}
    table("Categories under the gate", weak)
    if d["detection_recall"] is not None:
        out.extend(["", f"Detection recall on multi-garment photos: {d['detection_recall']:.0%}"])
    if d["top_confusions"]:
        out.extend(["", "## Most common mix-ups", "", "| label | guessed | count |", "|---|---|---|"])
        out += [f"| {c['label']} | {c['guessed']} | {c['count']} |" for c in d["top_confusions"]]
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("manifest", type=Path)
    ap.add_argument("--out", type=Path, default=Path("reports"))
    ap.add_argument("--no-detector", action="store_true")
    args = ap.parse_args()

    from .vision.models import FashionClipTagger, Florence2Detector, RembgBiRefNet

    pipe = Pipeline(RembgBiRefNet(), FashionClipTagger(), None if args.no_detector else Florence2Detector())
    d = evaluate(args.manifest, pipe).as_dict()
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "report.json").write_text(json.dumps(d, indent=2))
    (args.out / "report.md").write_text(to_markdown(d))
    print(to_markdown(d))
    raise SystemExit(0 if d["gate"]["passed"] else 1)


if __name__ == "__main__":
    main()

