import time

import jwt
import pytest
from fakes import FakeRemover, FakeTagger, red_shirt_png
from fastapi.testclient import TestClient

from dripd_ai import api
from dripd_ai.vision.pipeline import Pipeline

SECRET = "test-secret-at-least-32-characters-long"


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setenv("SUPABASE_JWT_SECRET", SECRET)
    fake = Pipeline(FakeRemover(), FakeTagger(["a photo of a t-shirt"]))
    api.app.dependency_overrides[api.get_pipeline] = lambda: fake
    yield TestClient(api.app)
    api.app.dependency_overrides.clear()


def token(sub="user-1", aud="authenticated"):
    return jwt.encode({"sub": sub, "aud": aud, "exp": int(time.time()) + 60}, SECRET, algorithm="HS256")


def auth():
    return {"Authorization": f"Bearer {token()}"}


def test_health_is_open(client):
    assert client.get("/health").json()["ok"]


def test_routes_need_a_valid_token(client):
    assert client.get("/v1/taxonomy").status_code == 401
    bad = {"Authorization": f"Bearer {token(aud='anon')}"}
    assert client.get("/v1/taxonomy", headers=bad).status_code == 401
    assert client.get("/v1/taxonomy", headers=auth()).status_code == 200


def test_analyze(client):
    r = client.post("/v1/items/analyze", headers=auth(), files={"photo": ("s.png", red_shirt_png(), "image/png")})
    assert r.status_code == 200
    g = r.json()["garments"][0]
    assert g["guesses"]["category"][0]["value"] == "t_shirt"
    assert g["cutout_png_b64"]


def test_analyze_rejects_non_images(client):
    r = client.post("/v1/items/analyze", headers=auth(), files={"photo": ("x.png", b"not an image", "image/png")})
    assert r.status_code == 400


def test_suggest_and_validate(client):
    items = [{"id": "a", "category": "kurta"}, {"id": "b", "category": "shalwar"}]
    r = client.post("/v1/outfits/suggest", headers=auth(), json={"items": items, "on": "2026-06-15"})
    assert r.json()["outfits"][0]["item_ids"] == ["a", "b"]
    r = client.post("/v1/outfits/validate", headers=auth(),
                    json={"items": [{"id": "a", "category": "shirt"}, {"id": "b", "category": "shalwar"}]})
    assert r.json()["ok"] is False


def test_unknown_category_is_422(client):
    r = client.post("/v1/outfits/suggest", headers=auth(),
                    json={"items": [{"id": "a", "category": "spacesuit"}], "on": "2026-06-15"})
    assert r.status_code == 422
