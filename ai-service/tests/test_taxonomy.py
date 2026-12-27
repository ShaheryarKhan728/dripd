from pathlib import Path

from dripd_ai import taxonomy as tx
from dripd_ai.export_taxonomy import TARGET, render


def test_ids_unique_and_formality_in_range():
    ids = [c.id for c in tx.CATEGORIES]
    assert len(ids) == len(set(ids))
    assert all(1 <= c.default_formality <= 5 and c.prompts for c in tx.CATEGORIES)


def test_every_role_has_desi_and_western_options():
    for role in (tx.Role.TOP, tx.Role.BOTTOM, tx.Role.ONE_PIECE, tx.Role.LAYER, tx.Role.SHOES):
        cultures = {c.culture for c in tx.CATEGORIES if c.role == role}
        assert tx.Culture.DESI in cultures and (tx.Culture.WESTERN in cultures or tx.Culture.ANY in cultures)


def test_menswear_and_womenswear_both_deep():
    men = sum("menswear" in c.wardrobes for c in tx.CATEGORIES)
    women = sum("womenswear" in c.wardrobes for c in tx.CATEGORIES)
    assert men >= 35 and women >= 35


def test_fabric_seasons_cover_every_fabric():
    assert set(tx.FABRIC_SEASONS) == set(tx.FABRICS)


def test_app_copy_is_in_sync():
    assert Path(TARGET).read_text() == render(), "run: python -m dripd_ai.export_taxonomy"
