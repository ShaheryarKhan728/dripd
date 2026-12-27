from conftest import make

from dripd_ai import rules
from dripd_ai.schemas import Modesty, Weather


def problems(*items, **kw):
    return rules.all_problems(list(items), **kw)


def test_kurta_shalwar_is_fine():
    assert problems(make("kurta"), make("shalwar"), make("peshawari_chappal")) == []


def test_kameez_with_jeans_is_fusion_and_allowed():
    assert problems(make("kameez", formality=3), make("jeans", formality=1)) == []


def test_western_shirt_never_with_shalwar():
    assert "doesn't go with shalwar" in problems(make("shirt"), make("shalwar"))[0]


def test_choli_only_with_lehenga_style_bottoms():
    assert problems(make("choli"), make("lehenga_skirt"), make("khussa")) == []
    assert problems(make("choli", formality=3), make("desi_trouser"))


def test_dupatta_only_with_desi_tops():
    assert problems(make("kameez"), make("shalwar"), make("dupatta")) == []
    assert "dupatta goes only with desi tops" in " ".join(problems(make("blouse"), make("trousers", formality=3),
                                                                   make("dupatta")))


def test_waistcoat_over_kurta_or_shirt_only():
    assert problems(make("kurta"), make("shalwar"), make("waistcoat")) == []
    assert problems(make("shirt"), make("chinos"), make("waistcoat")) == []
    assert problems(make("hoodie", formality=2), make("jeans", formality=2), make("waistcoat", formality=2))


def test_sherwani_needs_churidar_or_shalwar_and_khussa():
    ok = [make("kurta", formality=5), make("churidar", formality=5), make("sherwani"), make("khussa")]
    assert problems(*ok) == []
    bad_shoes = [make("kurta", formality=5), make("churidar", formality=5), make("sherwani"), make("loafers")]
    assert "khussa" in " ".join(problems(*bad_shoes))
    bad_bottom = [make("kurta", formality=5), make("desi_trouser", formality=5), make("sherwani")]
    assert "churidar or shalwar" in " ".join(problems(*bad_bottom))


def test_structure():
    assert "needs exactly one bottom" in problems(make("kurta"))[0]
    assert "one-piece doesn't need" in problems(make("saree"), make("kurta"))[0]
    assert problems(make("saree"), make("heels")) == []


def test_formality_spread():
    assert problems(make("t_shirt"), make("dress_pants"))  # 1 vs 4
    assert problems(make("office_shirt"), make("dress_pants")) == []  # 3 vs 4


def test_fusion_allows_wider_spread():
    # kurta (3) with jeans (1): spread 2 allowed as fusion
    assert problems(make("kurta"), make("jeans")) == []


def test_trainers_not_with_shalwar():
    assert problems(make("kurta"), make("shalwar"), make("trainers"))


def test_modesty_sleeves_and_cover_layer():
    m = Modesty(min_sleeve="elbow")
    assert problems(make("top", sleeve="sleeveless"), make("jeans", formality=2), modesty=m)
    assert problems(make("top", sleeve="sleeveless"), make("jeans", formality=2),
                    make("cardigan", sleeve="full"), modesty=m) == []


def test_modesty_dupatta_always_and_hijab():
    m = Modesty(dupatta="always")
    assert problems(make("kameez"), make("shalwar"), modesty=m)
    assert problems(make("kameez"), make("shalwar"), make("dupatta"), modesty=m) == []
    h = Modesty(hijab_always=True)
    assert problems(make("dress", formality=2), modesty=h)


def test_no_shorts():
    assert problems(make("t_shirt"), make("shorts"), modesty=Modesty(allow_shorts=False))


def test_weather_rain_trailing_hems_and_suede():
    rain = Weather(temp_c=30, precipitation_mm=8)
    assert "Long hems" in " ".join(problems(make("short_kurti", formality=4), make("sharara"), weather=rain))
    assert "Suede" in " ".join(problems(make("t_shirt"), make("jeans"), make("boots", fabric="suede"), weather=rain))


def test_weather_heat_and_cold():
    hot = Weather(temp_c=38)
    assert problems(make("kameez", fabric="khaddar"), make("shalwar"), weather=hot)
    assert problems(make("kameez", fabric="lawn"), make("shalwar"), weather=hot) == []
    cold = Weather(temp_c=2)
    assert problems(make("kameez", fabric="lawn"), make("shalwar"), weather=cold)
    assert problems(make("kameez", fabric="lawn"), make("shalwar"), make("shawl"), weather=cold) == []
