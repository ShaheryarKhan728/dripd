"""The three vision models, each behind a small interface so tests can use fakes.

- BackgroundRemover: BiRefNet through rembg. Never rembg's default model or
  "bria-rmbg": BRIA RMBG-2.0 needs a paid licence for commercial use.
- GarmentDetector: Florence-2 phrase grounding, to find several garments in one
  mirror selfie. (Not Ultralytics YOLO: AGPL.)
- Tagger: FashionCLIP zero-shot. Compares the cut-out with text prompts built
  from the tag set and returns probabilities, plus a 512-d image embedding.

Model weights download on first use and are cached by the libraries; set
HF_HOME / U2NET_HOME to a persistent volume on the GPU server.
"""

from __future__ import annotations

import os
from typing import Protocol

from PIL import Image

BIREFNET_MODEL = os.environ.get("DRIPD_BG_MODEL", "birefnet-general")
# The florence-community copy runs on Transformers' built-in Florence-2 (MIT, same weights as
# microsoft/Florence-2-large, whose remote code no longer loads on Transformers 5).
FLORENCE_MODEL = os.environ.get("DRIPD_DETECT_MODEL", "florence-community/Florence-2-large")
CLIP_MODEL = os.environ.get("DRIPD_CLIP_MODEL", "patrickjohncyh/fashion-clip")

if "bria" in BIREFNET_MODEL:
    raise RuntimeError("BRIA RMBG needs a paid commercial licence; use a birefnet model")


class BackgroundRemover(Protocol):
    name: str

    def remove(self, img: Image.Image) -> Image.Image: ...


class GarmentDetector(Protocol):
    name: str

    def detect(self, img: Image.Image, phrases: list[str]) -> list[tuple[str, tuple[float, float, float, float]]]:
        """Return (phrase, box) pairs; box is x0, y0, x1, y1 in pixels."""
        ...


class Tagger(Protocol):
    name: str

    def embed_image(self, img: Image.Image) -> list[float]: ...

    def embed_texts(self, texts: list[str]) -> list[list[float]]: ...


class RembgBiRefNet:
    def __init__(self, model: str = BIREFNET_MODEL):
        from rembg import new_session

        self.name = model
        self._session = new_session(model)

    def remove(self, img: Image.Image) -> Image.Image:
        from rembg import remove

        return remove(img, session=self._session, post_process_mask=True)


class Florence2Detector:
    def __init__(self, model: str = FLORENCE_MODEL, device: str | None = None):
        import torch
        from transformers import AutoProcessor, Florence2ForConditionalGeneration

        self.name = model
        self.device = device or ("cuda" if torch.cuda.is_available() else "cpu")
        dtype = torch.float16 if self.device == "cuda" else torch.float32
        self._model = Florence2ForConditionalGeneration.from_pretrained(model, dtype=dtype).to(self.device).eval()
        self._proc = AutoProcessor.from_pretrained(model)
        self._dtype = dtype

    def detect(self, img, phrases):
        task = "<CAPTION_TO_PHRASE_GROUNDING>"
        text = task + ". ".join(phrases)
        inputs = self._proc(text=text, images=img.convert("RGB"), return_tensors="pt").to(self.device, self._dtype)
        ids = self._model.generate(**inputs, max_new_tokens=512, num_beams=3)
        raw = self._proc.batch_decode(ids, skip_special_tokens=False)[0]
        parsed = self._proc.post_process_generation(raw, task=task, image_size=img.size)[task]
        return [(label, tuple(box)) for label, box in zip(parsed["labels"], parsed["bboxes"], strict=False)]


class FashionClipTagger:
    def __init__(self, model: str = CLIP_MODEL, device: str | None = None):
        import torch
        from transformers import CLIPModel, CLIPProcessor

        self.name = model
        self._torch = torch
        self.device = device or ("cuda" if torch.cuda.is_available() else "cpu")
        self._model = CLIPModel.from_pretrained(model).to(self.device).eval()
        self._proc = CLIPProcessor.from_pretrained(model)
        self._text_cache: dict[str, list[float]] = {}

    def embed_image(self, img):
        with self._torch.no_grad():
            inputs = self._proc(images=img.convert("RGB"), return_tensors="pt").to(self.device)
            v = _features(self._model.get_image_features(**inputs))
            v = v / v.norm(dim=-1, keepdim=True)
        return v[0].cpu().tolist()

    def embed_texts(self, texts):
        todo = [t for t in texts if t not in self._text_cache]
        if todo:
            with self._torch.no_grad():
                inputs = self._proc(text=todo, return_tensors="pt", padding=True, truncation=True).to(self.device)
                v = _features(self._model.get_text_features(**inputs))
                v = v / v.norm(dim=-1, keepdim=True)
            for t, row in zip(todo, v.cpu().tolist(), strict=True):
                self._text_cache[t] = row
        return [self._text_cache[t] for t in texts]


def _features(out):
    """Transformers 4 returns the projected embedding; 5 wraps it as pooler_output."""
    return out if hasattr(out, "norm") else out.pooler_output
