from datetime import date

from conftest import make

from dripd_ai import engine
from dripd_ai.schemas import Modesty, SuggestRequest, WearRecord, Weather

TODAY = date(2026, 6, 15)


def ids(resp):
    return [set(o.item_ids) for o in resp.outfits]


def test_suggests_valid_outfit_and_alternatives():
    closet = [
        make("kurta", id="k1", colours=["white"], fabric="cotton"),
        make("kurta", id="k2", colours=["navy"], fabric="lawn"),
        make("shalwar", id="s1", colours=["white"], fabric="cotton"),
        make("shirt", id="sh", colours=["light_blue"], fabric="cotton"),
        make("chinos", id="c1", colours=["beige"], fabric="cotton"),
        make("peshawari_chappal", id="p1", colours=["brown"]),
        make("loafers", id="l1", colours=["brown"]),
    ]
    resp = engine.suggest(SuggestRequest(items=closet, on=TODAY, dress_code="office",
                                         weather=Weather(temp_c=34)))
    assert len(resp.outfits) == 3
    assert len({frozenset(s - {"p1", "l1"}) for s in ids(resp)}) == 3
    for o in resp.outfits:
        assert {"p1", "l1"} & set(o.item_ids), "every outfit gets shoes"


def test_laundry_and_recent_wears_are_skipped():
    closet = [
        make("t_shirt", id="t1"), make("t_shirt", id="t2", status="laundry"), make("t_shirt", id="t3"),
        make("jeans", id="j1"),
    ]
    history = [WearRecord(item_ids=["t1", "j1"], worn_on=date(2026, 6, 14))]
    resp = engine.suggest(SuggestRequest(items=closet, on=TODAY, history=history, repeat_days=3))
    # j1 was worn yesterday too, so no bottom is left.
    assert resp.outfits == []
    assert "bottom" in resp.empty_reason

    history = [WearRecord(item_ids=["t1"], worn_on=date(2026, 6, 14))]
    resp = engine.suggest(SuggestRequest(items=closet, on=TODAY, history=history))
    assert ids(resp) == [{"t3", "j1"}]


def test_set_is_suggested_first_with_its_dupatta():
    closet = [
        make("kameez", id="k", set_id="suit1", colours=["pink"], fabric="lawn"),
        make("shalwar", id="s", set_id="suit1", colours=["pink"], fabric="lawn"),
        make("dupatta", id="d", set_id="suit1", colours=["pink"], fabric="chiffon"),
        make("desi_trouser", id="t", colours=["white"], fabric="cotton"),
        make("dupatta", id="d2", colours=["white"], fabric="chiffon"),
    ]
    resp = engine.suggest(SuggestRequest(items=closet, on=TODAY, dress_code="university",
                                         weather=Weather(temp_c=33)))
    assert set(resp.outfits[0].item_ids) == {"k", "s", "d"}
    assert "set" in resp.outfits[0].reasons[0]


def test_formal_items_not_repeated_to_same_event_group():
    closet = [
        make("kurta", id="k1", formality=5, colours=["gold"]),
        make("kurta", id="k2", formality=5, colours=["white"]),
        make("churidar", id="c", formality=5),
        make("sherwani", id="sw"),
        make("khussa", id="kh"),
    ]
    history = [WearRecord(item_ids=["k1", "c", "sw", "kh"], worn_on=date(2026, 5, 1), event_group="ali-wedding",
                          formality=5)]
    resp = engine.suggest(SuggestRequest(items=closet, on=TODAY, occasion="baraat", event_group="ali-wedding",
                                         history=history))
    # k1, c and sw were all seen by this wedding's guests; churidar too, so nothing is left.
    assert resp.outfits == []
    resp = engine.suggest(SuggestRequest(items=closet, on=TODAY, occasion="baraat", event_group="other",
                                         history=history))
    assert resp.outfits and "sw" in resp.outfits[0].item_ids


def test_cold_day_adds_a_layer():
    closet = [make("sweater", id="sw", fabric="wool"), make("jeans", id="j", fabric="denim"),
              make("coat", id="co", fabric="wool"), make("boots", id="b")]
    resp = engine.suggest(SuggestRequest(items=closet, on=date(2026, 1, 10), weather=Weather(temp_c=3)))
    assert set(resp.outfits[0].item_ids) == {"sw", "j", "co", "b"}


def test_modesty_settings_respected():
    closet = [make("t_shirt", id="t"), make("shorts", id="sh"), make("jeans", id="j"),
              make("kurti", id="ku", sleeve="full"), make("dupatta", id="d")]
    resp = engine.suggest(SuggestRequest(items=closet, on=TODAY, modesty=Modesty(allow_shorts=False,
                                                                                    dupatta="always")))
    for o in resp.outfits:
        assert "sh" not in o.item_ids
        if "ku" in o.item_ids:
            assert "d" in o.item_ids


def test_desi_occasion_prefers_desi():
    closet = [make("kurta", id="k", formality=4, colours=["white"]), make("shalwar", id="s", formality=4),
              make("office_shirt", id="o", formality=4, colours=["white"]), make("dress_pants", id="dp")]
    resp = engine.suggest(SuggestRequest(items=closet, on=TODAY, occasion="eid"))
    assert set(resp.outfits[0].item_ids) == {"k", "s"}


def test_empty_closet():
    resp = engine.suggest(SuggestRequest(items=[], on=TODAY))
    assert resp.outfits == [] and resp.empty_reason
