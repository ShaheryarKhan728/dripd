"""Fake models so the pipeline, API and eval tool run without weights or a GPU."""

import hashlib

import numpy as np
from PIL import Image


class FakeRemover:
    name = "fake-bg"

    def remove(self, img):
        # Treat near-white pixels as background.
        rgba = np.asarray(img.convert("RGBA")).copy()
        bg = (rgba[..., :3] > 235).all(-1)
        rgba[..., 3] = np.where(bg, 0, 255)
        return Image.fromarray(rgba, "RGBA")


class FakeTagger:
    """Embeds text by hashing; embeds an image as the text vector of `answer`.

    So the 'model' always ranks prompts containing `answer` first.
    """

    name = "fake-clip"
    dim = 512

    def __init__(self, answers):
        self.answers = answers  # list of prompts the image should match, cycled

    def _vec(self, text):
        seed = int.from_bytes(hashlib.sha256(text.encode()).digest()[:8], "little")
        v = np.random.default_rng(seed).standard_normal(self.dim)
        return v / np.linalg.norm(v)

    def embed_texts(self, texts):
        return [self._vec(t).tolist() for t in texts]

    def embed_image(self, img):
        v = sum(self._vec(a) for a in self.answers)
        return (v / np.linalg.norm(v)).tolist()


class FakeDetector:
    name = "fake-detector"

    def __init__(self, boxes):
        self._boxes = boxes

    def detect(self, img, phrases):
        return [("garment", b) for b in self._boxes]


def red_shirt_png(size=(200, 300)):
    import io

    img = Image.new("RGB", size, (255, 255, 255))
    img.paste((200, 30, 40), (40, 40, size[0] - 40, size[1] - 40))
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()
