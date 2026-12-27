import itertools

import pytest

from dripd_ai.schemas import Item

_ids = itertools.count(1)


def make(category, **kw) -> Item:
    kw.setdefault("id", f"{category}-{next(_ids)}")
    kw.setdefault("colours", ["white"])
    return Item(category=category, **kw)


@pytest.fixture
def item():
    return make
