from fakes import FakeDetector, FakeRemover, FakeTagger, red_shirt_png
from PIL import Image

from dripd_ai.vision.colours import garment_colours
from dripd_ai.vision.pipeline import Pipeline


def test_colours_from_pixels():
    img = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
    img.paste((28, 36, 72, 255), (0, 0, 100, 70))  # navy
    img.paste((245, 245, 245, 255), (0, 70, 100, 100))  # white
    cols = garment_colours(img)
    assert [c for c, _ in cols] == ["navy", "white"]
    assert abs(cols[0][1] - 0.7) < 0.02


def test_transparent_image_has_no_colours():
    assert garment_colours(Image.new("RGBA", (10, 10), (0, 0, 0, 0))) == []


def test_pipeline_single_garment():
    pipe = Pipeline(FakeRemover(), FakeTagger(["a photo of a kameez, a long Pakistani tunic for women",
                                               "a printed lawn shirt from a shalwar kameez suit",
                                               "a garment made of fine lightweight lawn cotton",
                                               "a garment with no embroidery"]))
    resp = pipe.analyze(red_shirt_png())
    assert len(resp.garments) == 1
    g = resp.garments[0].guesses
    assert g["category"][0].value == "kameez"
    assert len(g["category"]) == 3
    assert g["colours"][0].value == "red"
    assert g["fabric"][0].value == "lawn"
    assert [s.value for s in g["seasons"]] == ["summer", "monsoon"]
    assert g["formality"][0].value == "3"
    assert resp.model_versions == {"background": "fake-bg", "tagger": "fake-clip"}


def test_pipeline_multi_garment_dedups_boxes():
    det = FakeDetector([(0, 0, 100, 150), (2, 2, 101, 151), (0, 150, 200, 300), (0, 0, 3, 3)])
    pipe = Pipeline(FakeRemover(), FakeTagger(["a photo of shorts"]), det)
    resp = pipe.analyze(red_shirt_png(), multi=True)
    # Overlapping duplicate dropped, tiny box dropped.
    assert len(resp.garments) == 2
    assert resp.garments[0].guesses["category"][0].value == "shorts"
    assert "sleeve" not in resp.garments[0].guesses  # bottoms have no sleeves
