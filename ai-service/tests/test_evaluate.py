import json

from fakes import FakeRemover, FakeTagger, red_shirt_png

from dripd_ai.evaluate import evaluate, to_markdown
from dripd_ai.vision.pipeline import Pipeline


def test_report_and_gate(tmp_path):
    (tmp_path / "a.png").write_bytes(red_shirt_png())
    rows = [
        {"image": "a.png", "culture": "desi", "wardrobe": "women", "shot": "flat_lay",
         "garments": [{"labels": {"category": "kameez", "colours": ["red"]}}]},
        {"image": "a.png", "culture": "western", "wardrobe": "men", "shot": "hanger",
         "garments": [{"labels": {"category": "t_shirt"}}]},
    ]
    m = tmp_path / "manifest.jsonl"
    m.write_text("\n".join(json.dumps(r) for r in rows))
    pipe = Pipeline(FakeRemover(), FakeTagger(["a photo of a kameez, a long Pakistani tunic for women"]))
    d = evaluate(m, pipe).as_dict()
    assert d["slices"]["desi/women"]["top1"] == 1.0
    assert d["slices"]["western/men"]["top1"] == 0.0
    assert d["fields"]["colours"]["top1"] == 1.0
    assert not d["gate"]["passed"]
    assert "western/men" in d["gate"]["failing_slices"]
    assert "desi/men (no photos)" in d["gate"]["failing_slices"]
    assert d["top_confusions"][0] == {"label": "t_shirt", "guessed": "kameez", "count": 1}
    assert "NOT PASSED" in to_markdown(d)
