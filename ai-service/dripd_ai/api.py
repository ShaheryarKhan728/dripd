"""HTTP API. Every route except /health needs a Supabase access token."""

from __future__ import annotations

import os
from datetime import date
from functools import lru_cache
from typing import Annotated

import httpx
import jwt
from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, Query, UploadFile

from . import __version__, engine, rules
from . import taxonomy as tx
from . import weather as wx
from .schemas import AnalyzeResponse, SuggestRequest, SuggestResponse, ValidateRequest, ValidateResponse, Weather
from .vision.pipeline import Pipeline

MAX_UPLOAD = 12 * 1024 * 1024

app = FastAPI(title="Dripd AI", version=__version__)


def current_user(authorization: Annotated[str | None, Header()] = None) -> str:
    """Verify a Supabase JWT (HS256 with the project's JWT secret) and return the user id."""
    secret = os.environ.get("SUPABASE_JWT_SECRET")
    if not secret:
        raise HTTPException(500, "SUPABASE_JWT_SECRET is not set")
    if not authorization or not authorization.lower().startswith("bearer "):
        raise HTTPException(401, "Missing bearer token")
    try:
        claims = jwt.decode(authorization[7:], secret, algorithms=["HS256"], audience="authenticated")
    except jwt.PyJWTError as e:
        raise HTTPException(401, f"Invalid token: {e}") from None
    return claims["sub"]


User = Annotated[str, Depends(current_user)]


@lru_cache(maxsize=1)
def get_pipeline() -> Pipeline:
    from .vision.models import FashionClipTagger, Florence2Detector, RembgBiRefNet

    detector = None if os.environ.get("DRIPD_DISABLE_DETECTOR") == "1" else Florence2Detector()
    return Pipeline(remover=RembgBiRefNet(), tagger=FashionClipTagger(), detector=detector)


@lru_cache(maxsize=1)
def get_weather_client() -> wx.MetNorwayClient:
    return wx.MetNorwayClient()


@app.get("/health")
def health():
    return {"ok": True, "version": __version__}


@app.get("/v1/taxonomy")
def taxonomy(_: User):
    return tx.export()


@app.post("/v1/items/analyze", response_model=AnalyzeResponse)
async def analyze(
    _: User,
    pipeline: Annotated[Pipeline, Depends(get_pipeline)],
    photo: UploadFile = File(...),
    multi: bool = Form(False),
):
    data = await photo.read()
    if len(data) > MAX_UPLOAD:
        raise HTTPException(413, "Photo is larger than 12 MB")
    try:
        return pipeline.analyze(data, multi=multi)
    except OSError as e:  # PIL raises this for files that aren't images
        raise HTTPException(400, f"Not a readable image: {e}") from None


@app.post("/v1/outfits/suggest", response_model=SuggestResponse)
def suggest(_: User, req: SuggestRequest):
    return engine.suggest(req)


@app.post("/v1/outfits/validate", response_model=ValidateResponse)
def validate(_: User, req: ValidateRequest):
    problems = rules.all_problems(req.items, req.modesty)
    return ValidateResponse(ok=not problems, problems=problems)


@app.get("/v1/weather", response_model=Weather)
def weather(
    _: User,
    client: Annotated[wx.MetNorwayClient, Depends(get_weather_client)],
    lat: float = Query(..., ge=-90, le=90),
    lon: float = Query(..., ge=-180, le=180),
    on: date = Query(...),
    tz: str = Query("Asia/Karachi"),
):
    try:
        body = client.forecast(lat, lon)
    except (httpx.HTTPError, ValueError) as e:  # MET outage: the app carries on without weather
        raise HTTPException(503, f"Weather unavailable: {e}") from None
    summary = wx.day_summary(body, on, tz)
    if summary is None:
        raise HTTPException(404, "No forecast for that date")
    return summary
