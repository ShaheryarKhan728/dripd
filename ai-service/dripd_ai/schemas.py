"""Request and response shapes shared by the API, the outfit engine and the eval tool."""

from __future__ import annotations

from datetime import date
from typing import Literal

from pydantic import BaseModel, Field, field_validator

from . import taxonomy as tx


class Item(BaseModel):
    id: str
    category: str
    colours: list[str] = Field(default_factory=list)
    pattern: str | None = None
    fabric: str | None = None
    embroidery: str = "none"
    formality: int | None = None
    seasons: list[str] = Field(default_factory=list)
    fit: str | None = None
    sleeve: str | None = None
    status: str = "clean"
    set_id: str | None = None
    embedding: list[float] | None = None

    @field_validator("category")
    @classmethod
    def _known_category(cls, v: str) -> str:
        if v not in tx.CATEGORY_BY_ID:
            raise ValueError(f"unknown category {v!r}")
        return v

    @property
    def cat(self) -> tx.Category:
        return tx.CATEGORY_BY_ID[self.category]

    @property
    def role(self) -> tx.Role:
        return self.cat.role

    @property
    def level(self) -> int:
        """Formality 1-5: the user's value, else the category default nudged by embroidery."""
        if self.formality is not None:
            return self.formality
        base = self.cat.default_formality
        if self.embroidery == "heavy":
            base += 1
        return max(1, min(5, base))

    @property
    def effective_seasons(self) -> tuple[str, ...]:
        if self.seasons:
            return tuple(self.seasons)
        if self.fabric and self.fabric in tx.FABRIC_SEASONS:
            return tx.FABRIC_SEASONS[self.fabric]
        return tx.SEASONS


class Modesty(BaseModel):
    min_sleeve: str = "sleeveless"
    dupatta: Literal["always", "optional", "never"] = "optional"
    allow_shorts: bool = True
    hijab_always: bool = False


class WearRecord(BaseModel):
    item_ids: list[str]
    worn_on: date
    liked: bool | None = None
    # Who saw it: the event series (a wedding) or a named group (office).
    event_group: str | None = None
    formality: int | None = None


class Weather(BaseModel):
    temp_c: float
    feels_like_c: float | None = None
    precipitation_mm: float = 0.0
    wind_ms: float = 0.0
    # Probability of rain 0-100 when the source gives one.
    rain_chance: float | None = None

    @property
    def feel(self) -> float:
        return self.feels_like_c if self.feels_like_c is not None else self.temp_c

    @property
    def rainy(self) -> bool:
        return self.precipitation_mm >= 0.5 or (self.rain_chance or 0) >= 60


class SuggestRequest(BaseModel):
    items: list[Item]
    on: date
    dress_code: str = "casual"
    occasion: str | None = None
    event_group: str | None = None
    weather: Weather | None = None
    modesty: Modesty = Field(default_factory=Modesty)
    history: list[WearRecord] = Field(default_factory=list)
    repeat_days: int = Field(3, ge=0, le=60)
    count: int = Field(3, ge=1, le=10)


class OutfitSuggestion(BaseModel):
    item_ids: list[str]
    score: float
    reasons: list[str]
    notes: list[str] = Field(default_factory=list)


class SuggestResponse(BaseModel):
    outfits: list[OutfitSuggestion]
    # Why nothing came back, when it didn't: lets the app say "add a bottom".
    empty_reason: str | None = None


class ValidateRequest(BaseModel):
    items: list[Item]
    modesty: Modesty = Field(default_factory=Modesty)


class ValidateResponse(BaseModel):
    ok: bool
    problems: list[str]


class TagGuess(BaseModel):
    value: str
    score: float


class GarmentResult(BaseModel):
    box: list[float] | None = None  # x0, y0, x1, y1 in source pixels
    cutout_png_b64: str
    guesses: dict[str, list[TagGuess]]
    embedding: list[float] | None = None


class AnalyzeResponse(BaseModel):
    garments: list[GarmentResult]
    model_versions: dict[str, str]
