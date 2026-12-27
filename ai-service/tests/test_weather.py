from datetime import date

import httpx
import pytest

from dripd_ai import weather as wx


def _body():
    steps = []
    for h in range(24):
        steps.append({
            "time": f"2026-06-15T{h:02d}:00:00Z",
            "data": {
                "instant": {"details": {"air_temperature": 28 + h % 10, "wind_speed": 3.0,
                                        "relative_humidity": 40}},
                "next_1_hours": {"details": {"precipitation_amount": 1.0 if h == 10 else 0.0}},
            },
        })
    return {"properties": {"timeseries": steps}}


def test_day_summary_uses_local_daytime_hours():
    # Karachi is UTC+5: local 08-20 is 03-15 UTC.
    w = wx.day_summary(_body(), date(2026, 6, 15), "Asia/Karachi")
    assert w.temp_c == 37
    assert w.precipitation_mm == 1.0
    assert w.rainy
    assert wx.day_summary(_body(), date(2026, 7, 1), "Asia/Karachi") is None


def test_apparent_temp_humid_heat_feels_hotter():
    assert wx.apparent_temp(35, 80, 1) > wx.apparent_temp(35, 20, 1)
    assert wx.apparent_temp(5, 50, 10) < 5


def test_client_sends_user_agent_rounds_coords_and_caches():
    calls = []

    def handler(req: httpx.Request):
        calls.append(req)
        return httpx.Response(200, json=_body(), headers={"Expires": "Wed, 01 Jan 2099 00:00:00 GMT",
                                                          "Last-Modified": "Mon, 15 Jun 2026 00:00:00 GMT"})

    client = wx.MetNorwayClient("dripd-test/0.1 test@example.org", httpx.Client(transport=httpx.MockTransport(handler)))
    client.forecast(31.520369, 74.358749)
    client.forecast(31.521, 74.359)  # same ~1 km cell: served from cache
    assert len(calls) == 1
    assert calls[0].headers["User-Agent"].startswith("dripd-test")
    assert calls[0].url.params["lat"] == "31.52" and calls[0].url.params["lon"] == "74.36"


def test_client_requires_user_agent(monkeypatch):
    monkeypatch.delenv("WEATHER_USER_AGENT", raising=False)
    with pytest.raises(RuntimeError):
        wx.MetNorwayClient()
