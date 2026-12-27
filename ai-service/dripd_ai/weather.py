"""Daily weather from MET Norway's Locationforecast 2.0.

Terms we follow (https://api.met.no/doc/TermsOfService):
- An identifying User-Agent with contact details (WEATHER_USER_AGENT env var).
- Coordinates rounded (we use 2 decimals, about 1 km, so nearby users share
  one cached forecast; MET allows at most 4).
- Respect Expires, send If-Modified-Since, never poll faster than that.
- Credit "Weather data from MET Norway" (CC BY 4.0) in the app.

The app never calls MET directly: it asks this service, which caches.
"""

from __future__ import annotations

import math
import os
import threading
import time
from dataclasses import dataclass
from datetime import date, datetime
from email.utils import parsedate_to_datetime
from zoneinfo import ZoneInfo

import httpx

from .schemas import Weather

MET_URL = "https://api.met.no/weatherapi/locationforecast/2.0/compact"
DAY_START, DAY_END = 8, 20  # local hours that count as "the day you're dressed for"


@dataclass
class _Entry:
    body: dict
    expires: float
    last_modified: str | None


class MetNorwayClient:
    def __init__(self, user_agent: str | None = None, http: httpx.Client | None = None):
        ua = user_agent or os.environ.get("WEATHER_USER_AGENT")
        if not ua:
            raise RuntimeError("Set WEATHER_USER_AGENT, e.g. 'dripd/0.1 https://github.com/<you>/dripd'")
        self._http = http or httpx.Client(timeout=10, headers={"User-Agent": ua})
        if http is not None:
            self._http.headers["User-Agent"] = ua
        self._cache: dict[tuple[float, float], _Entry] = {}
        self._lock = threading.Lock()

    @staticmethod
    def key(lat: float, lon: float) -> tuple[float, float]:
        return round(lat, 2), round(lon, 2)

    def forecast(self, lat: float, lon: float) -> dict:
        k = self.key(lat, lon)
        with self._lock:
            entry = self._cache.get(k)
        if entry and entry.expires > time.time():
            return entry.body
        headers = {}
        if entry and entry.last_modified:
            headers["If-Modified-Since"] = entry.last_modified
        r = self._http.get(MET_URL, params={"lat": f"{k[0]:.2f}", "lon": f"{k[1]:.2f}"}, headers=headers)
        if r.status_code == 304 and entry:
            body = entry.body
        else:
            r.raise_for_status()
            body = r.json()
        expires = time.time() + 1800
        if exp := r.headers.get("Expires"):
            try:
                expires = parsedate_to_datetime(exp).timestamp()
            except (TypeError, ValueError):
                pass
        with self._lock:
            self._cache[k] = _Entry(body, expires, r.headers.get("Last-Modified") or (entry and entry.last_modified))
        return body


def apparent_temp(temp_c: float, humidity: float | None, wind_ms: float) -> float:
    """Feels-like temperature: Steadman's apparent temperature (used by BoM Australia)."""
    if humidity is None:
        humidity = 50.0
    e = humidity / 100 * 6.105 * math.exp(17.27 * temp_c / (237.7 + temp_c))
    return round(temp_c + 0.33 * e - 0.70 * wind_ms - 4.00, 1)


def day_summary(body: dict, on: date, tz: str) -> Weather | None:
    """Summarise the daytime hours of `on` (local time) into one Weather."""
    zone = ZoneInfo(tz)
    temps, feels, winds = [], [], []
    precip = 0.0
    for step in body.get("properties", {}).get("timeseries", []):
        t = datetime.fromisoformat(step["time"]).astimezone(zone)
        if t.date() != on or not (DAY_START <= t.hour <= DAY_END):
            continue
        d = step["data"]["instant"]["details"]
        temp = d.get("air_temperature")
        if temp is None:
            continue
        wind = d.get("wind_speed", 0.0)
        temps.append(temp)
        winds.append(wind)
        feels.append(apparent_temp(temp, d.get("relative_humidity"), wind))
        nxt = step["data"].get("next_1_hours") or step["data"].get("next_6_hours")
        if nxt:
            amount = nxt.get("details", {}).get("precipitation_amount", 0.0)
            # 6-hour amounts overlap the next steps; count a share per hour.
            precip += amount if "next_1_hours" in step["data"] else amount / 6
    if not temps:
        return None
    return Weather(
        temp_c=round(max(temps), 1),
        feels_like_c=round(sum(feels) / len(feels), 1),
        precipitation_mm=round(precip, 1),
        wind_ms=round(max(winds), 1),
    )


def to_fahrenheit(c: float) -> float:
    return round(c * 9 / 5 + 32, 1)

