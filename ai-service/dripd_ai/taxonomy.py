"""The Dripd tag set: one vocabulary for desi and Western clothes.

This module is the single source of truth. `python -m dripd_ai.export_taxonomy`
writes it to `app/assets/taxonomy.json` so the Flutter app shows the same
labels the AI proposes. A test fails if the two drift apart.
"""

from __future__ import annotations

from dataclasses import asdict, dataclass, field
from enum import StrEnum


class Role(StrEnum):
    TOP = "top"
    BOTTOM = "bottom"
    ONE_PIECE = "one_piece"
    LAYER = "layer"
    DRAPE = "drape"
    SHOES = "shoes"
    EXTRA = "extra"


class Culture(StrEnum):
    WESTERN = "western"
    DESI = "desi"
    ANY = "any"


@dataclass(frozen=True)
class Category:
    id: str
    label: str
    role: Role
    culture: Culture
    # Which starting wardrobes show this category first. Everyone can use every
    # category; this only orders pickers and the style quiz.
    wardrobes: tuple[str, ...]
    default_formality: int
    # Words FashionCLIP compares the photo against. Several phrasings per
    # category; scores are averaged. Desi items get a plain-English description
    # as well as the name, because the model saw far fewer desi captions.
    prompts: tuple[str, ...]
    # True for long, flowing hems that drag in monsoon rain.
    trailing_hem: bool = False


M, W, B = ("menswear",), ("womenswear",), ("menswear", "womenswear")


def _c(id, label, role, culture, wardrobes, formality, *prompts, trailing_hem=False):
    return Category(id, label, role, culture, wardrobes, formality, tuple(prompts), trailing_hem)


R, C = Role, Culture

CATEGORIES: tuple[Category, ...] = (
    # Tops, Western
    _c("t_shirt", "T-shirt", R.TOP, C.WESTERN, B, 1, "a t-shirt", "a plain crew neck tee"),
    _c("shirt", "Shirt", R.TOP, C.WESTERN, B, 2, "a casual button-up shirt", "a casual shirt with collar"),
    _c("office_shirt", "Office shirt", R.TOP, C.WESTERN, B, 3, "a formal dress shirt", "a crisp office shirt"),
    _c("polo", "Polo", R.TOP, C.WESTERN, B, 2, "a polo shirt"),
    _c("henley", "Henley", R.TOP, C.WESTERN, M, 2, "a henley shirt with a buttoned placket"),
    _c("waffle_knit", "Waffle knit", R.TOP, C.WESTERN, B, 2, "a waffle knit top", "a thermal waffle textured shirt"),
    _c("top", "Top", R.TOP, C.WESTERN, W, 2, "a women's top", "a fashion top"),
    _c("blouse", "Blouse", R.TOP, C.WESTERN, W, 3, "a blouse"),
    _c("sweater", "Sweater", R.TOP, C.WESTERN, B, 2, "a knit sweater", "a jumper"),
    _c("hoodie", "Hoodie", R.TOP, C.WESTERN, B, 1, "a hoodie", "a hooded sweatshirt"),
    # Tops, desi
    _c("kameez", "Kameez", R.TOP, C.DESI, W, 3, "a kameez, a long Pakistani tunic for women",
       "a printed lawn shirt from a shalwar kameez suit"),
    _c("kurta", "Kurta", R.TOP, C.DESI, M, 3, "a men's kurta, a long collarless tunic",
       "a plain kurta from a kurta shalwar"),
    _c("kurti", "Kurti", R.TOP, C.DESI, W, 2, "a kurti, a knee length tunic top"),
    _c("short_kurti", "Short kurti", R.TOP, C.DESI, W, 2,
       "a short kurti, a hip length tunic top"),
    _c("choli", "Choli", R.TOP, C.DESI, W, 4, "a choli, a short fitted embroidered blouse worn with a lehenga"),
    # Bottoms, Western
    _c("jeans", "Jeans", R.BOTTOM, C.WESTERN, B, 1, "blue jeans", "denim jeans"),
    _c("baggy_jeans", "Baggy jeans", R.BOTTOM, C.WESTERN, B, 1, "baggy wide leg jeans"),
    _c("trousers", "Trousers", R.BOTTOM, C.WESTERN, B, 2, "casual trousers", "pants"),
    _c("baggy_trousers", "Baggy trousers", R.BOTTOM, C.WESTERN, B, 2, "baggy wide leg trousers"),
    _c("dress_pants", "Dress pants", R.BOTTOM, C.WESTERN, B, 4, "formal dress pants", "suit trousers"),
    _c("chinos", "Chinos", R.BOTTOM, C.WESTERN, B, 2, "chinos", "khaki chino pants"),
    _c("shorts", "Shorts", R.BOTTOM, C.WESTERN, B, 1, "shorts"),
    _c("skirt", "Skirt", R.BOTTOM, C.WESTERN, W, 2, "a skirt"),
    # Bottoms, desi
    _c("shalwar", "Shalwar", R.BOTTOM, C.DESI, B, 3, "a shalwar, loose baggy pleated trousers gathered at the ankle"),
    _c("churidar", "Churidar", R.BOTTOM, C.DESI, B, 3, "churidar, tight fitted trousers bunched at the ankle"),
    _c("cigarette_pants", "Cigarette pants", R.BOTTOM, C.DESI, W, 2, "cigarette pants, slim straight cropped trousers"),
    _c("desi_trouser", "Trouser (desi cut)", R.BOTTOM, C.DESI, B, 3, "a straight plain trouser from a Pakistani suit"),
    _c("sharara", "Sharara", R.BOTTOM, C.DESI, W, 4, "a sharara, wide flared trousers flaring from the knee",
       trailing_hem=True),
    _c("gharara", "Gharara", R.BOTTOM, C.DESI, W, 4, "a gharara, wide trousers gathered at the knee and flared",
       trailing_hem=True),
    _c("lehenga_skirt", "Lehenga skirt", R.BOTTOM, C.DESI, W, 5, "a lehenga, a long heavy embroidered bridal skirt",
       trailing_hem=True),
    _c("dhoti_shalwar", "Dhoti shalwar", R.BOTTOM, C.DESI, B, 2, "a dhoti shalwar, draped low crotch trousers"),
    # One-piece
    _c("dress", "Dress", R.ONE_PIECE, C.WESTERN, W, 3, "a dress"),
    _c("jumpsuit", "Jumpsuit", R.ONE_PIECE, C.WESTERN, W, 2, "a jumpsuit"),
    _c("saree", "Saree", R.ONE_PIECE, C.DESI, W, 4, "a saree, a long draped fabric garment", trailing_hem=True),
    _c("anarkali", "Anarkali", R.ONE_PIECE, C.DESI, W, 4, "an anarkali, a long flared frock style dress",
       trailing_hem=True),
    _c("maxi", "Maxi", R.ONE_PIECE, C.DESI, W, 3, "a maxi, a floor length gown", trailing_hem=True),
    _c("abaya", "Abaya", R.ONE_PIECE, C.DESI, W, 2, "an abaya, a long loose robe"),
    # Layers, Western
    _c("blazer", "Blazer", R.LAYER, C.WESTERN, B, 4, "a blazer", "a suit jacket"),
    _c("jacket", "Jacket", R.LAYER, C.WESTERN, B, 2, "a jacket", "a bomber or denim jacket"),
    _c("coat", "Coat", R.LAYER, C.WESTERN, B, 3, "a long winter coat", "an overcoat"),
    _c("cardigan", "Cardigan", R.LAYER, C.WESTERN, B, 2, "a cardigan"),
    # Layers, desi
    _c("waistcoat", "Waistcoat", R.LAYER, C.DESI, M, 3, "a waistcoat", "a sleeveless vest worn over a kurta"),
    _c("prince_coat", "Prince coat", R.LAYER, C.DESI, M, 5,
       "a prince coat, a long fitted formal coat with a band collar"),
    _c("sherwani", "Sherwani", R.LAYER, C.DESI, M, 5, "a sherwani, a long embroidered groom's coat"),
    _c("shawl", "Shawl", R.LAYER, C.DESI, B, 3, "a shawl", "a woollen wrap"),
    _c("chadar", "Chadar", R.LAYER, C.DESI, B, 2, "a chadar, a large plain blanket wrap"),
    # Drapes
    _c("scarf", "Scarf", R.DRAPE, C.WESTERN, B, 2, "a scarf"),
    _c("dupatta", "Dupatta", R.DRAPE, C.DESI, W, 3, "a dupatta, a long light sheer stole worn with a kameez"),
    _c("stole", "Stole", R.DRAPE, C.ANY, W, 2, "a stole, a wide wrap scarf"),
    _c("hijab", "Hijab", R.DRAPE, C.ANY, W, 2, "a hijab, a headscarf"),
    # Shoes, Western
    _c("trainers", "Trainers", R.SHOES, C.WESTERN, B, 1, "trainers", "sneakers"),
    _c("loafers", "Loafers", R.SHOES, C.WESTERN, B, 3, "loafers"),
    _c("oxfords", "Oxfords", R.SHOES, C.WESTERN, M, 4, "oxford shoes", "formal leather lace-up shoes"),
    _c("boots", "Boots", R.SHOES, C.WESTERN, B, 2, "boots"),
    _c("heels", "Heels", R.SHOES, C.WESTERN, W, 4, "high heels"),
    _c("sandals", "Sandals", R.SHOES, C.ANY, B, 1, "sandals"),
    # Shoes, desi
    _c("khussa", "Khussa", R.SHOES, C.DESI, B, 4,
       "a khussa, a flat embroidered leather slip-on shoe with a pointed toe"),
    _c("peshawari_chappal", "Peshawari chappal", R.SHOES, C.DESI, M, 3,
       "a peshawari chappal, a leather sandal with a closed toe and back strap"),
    _c("kolhapuri", "Kolhapuri", R.SHOES, C.DESI, B, 2, "a kolhapuri, a flat braided leather sandal with a toe ring"),
    # Extras
    _c("watch", "Watch", R.EXTRA, C.ANY, B, 3, "a wrist watch"),
    _c("bag", "Bag", R.EXTRA, C.ANY, B, 2, "a handbag", "a backpack"),
    _c("belt", "Belt", R.EXTRA, C.WESTERN, B, 3, "a belt"),
    _c("tie", "Tie", R.EXTRA, C.WESTERN, M, 4, "a necktie"),
    _c("jewellery_set", "Jewellery set", R.EXTRA, C.DESI, W, 5, "a jewellery set with necklace and earrings"),
    _c("clutch", "Clutch", R.EXTRA, C.ANY, W, 4, "a small clutch purse"),
    _c("topi", "Topi", R.EXTRA, C.DESI, M, 3, "a topi, a small round prayer cap"),
    _c("turban", "Turban", R.EXTRA, C.DESI, M, 4, "a turban", "a pagri"),
)

CATEGORY_BY_ID: dict[str, Category] = {c.id: c for c in CATEGORIES}

COLOURS: tuple[str, ...] = (
    "black", "white", "off_white", "grey", "navy", "blue", "light_blue", "teal",
    "green", "olive", "mint", "yellow", "mustard", "orange", "peach", "red",
    "maroon", "pink", "magenta", "purple", "lilac", "brown", "beige", "camel",
    "gold", "silver",
)

PATTERNS: tuple[str, ...] = (
    "solid", "striped", "checked", "floral", "printed", "paisley", "geometric",
    "polka_dot", "animal_print", "embroidered_motif", "block_print", "tie_dye",
)

FABRICS: tuple[str, ...] = (
    "lawn", "cotton", "khaddar", "karandi", "linen", "chiffon", "silk", "velvet",
    "denim", "wool", "jersey", "polyester", "leather", "suede", "organza", "net",
)

EMBROIDERY: tuple[str, ...] = ("none", "light", "heavy")
SEASONS: tuple[str, ...] = ("summer", "monsoon", "winter", "spring_autumn")
FITS: tuple[str, ...] = ("slim", "regular", "relaxed", "oversized")
# Ordered from least to most coverage; modesty settings compare by index.
SLEEVES: tuple[str, ...] = ("sleeveless", "short", "elbow", "three_quarter", "full")
STATUSES: tuple[str, ...] = ("clean", "laundry", "archived")

# Which seasons a fabric is normally worn in. Used to fill `seasons` when the
# user does not set it, and by the weather filter.
FABRIC_SEASONS: dict[str, tuple[str, ...]] = {
    "lawn": ("summer", "monsoon"),
    "cotton": ("summer", "monsoon", "spring_autumn"),
    "linen": ("summer", "spring_autumn"),
    "chiffon": ("summer", "spring_autumn"),
    "khaddar": ("winter",),
    "karandi": ("winter",),
    "wool": ("winter",),
    "velvet": ("winter",),
    "silk": ("spring_autumn", "winter"),
    "denim": ("spring_autumn", "winter", "summer"),
    "jersey": ("summer", "spring_autumn", "winter"),
    "polyester": ("spring_autumn", "winter"),
    "leather": ("spring_autumn", "winter"),
    "suede": ("spring_autumn", "winter"),
    "organza": ("summer", "spring_autumn"),
    "net": ("summer", "spring_autumn", "winter"),
}

# Occasion and dress-code formality bands. Events are looked up first, then the
# day's dress code.
DRESS_CODES: dict[str, tuple[int, int]] = {
    "home": (1, 2),
    "casual": (1, 2),
    "beach_casual": (1, 2),
    "university": (1, 3),
    "school": (1, 3),
    "smart_casual": (2, 3),
    "business_casual": (2, 4),
    "jummah": (2, 4),
    "office": (3, 4),
    "formal": (4, 5),
}

OCCASION_FORMALITY: dict[str, tuple[int, int]] = {
    "eid": (3, 5),
    "chaand_raat": (2, 4),
    "dholki": (2, 3),
    "mehndi": (3, 4),
    "baraat": (5, 5),
    "walima": (4, 5),
    "nikah": (4, 5),
    "funeral": (2, 3),
    "christmas": (3, 4),
    "new_year": (3, 5),
    "wedding": (4, 5),
    "diwali": (3, 5),
    "prom": (4, 5),
    "party": (3, 4),
}

# Occasions that lean to desi clothes; the scorer gives desi pieces a bonus.
DESI_OCCASIONS = frozenset(
    {"eid", "chaand_raat", "dholki", "mehndi", "baraat", "walima", "nikah", "jummah", "diwali", "funeral"}
)


@dataclass
class TaxonomyExport:
    version: int
    categories: list[dict] = field(default_factory=list)
    colours: list[str] = field(default_factory=list)
    patterns: list[str] = field(default_factory=list)
    fabrics: list[str] = field(default_factory=list)
    embroidery: list[str] = field(default_factory=list)
    seasons: list[str] = field(default_factory=list)
    fits: list[str] = field(default_factory=list)
    sleeves: list[str] = field(default_factory=list)
    dress_codes: list[str] = field(default_factory=list)
    occasions: list[str] = field(default_factory=list)


TAXONOMY_VERSION = 1


def export() -> dict:
    cats = []
    for c in CATEGORIES:
        d = asdict(c)
        d["role"] = c.role.value
        d["culture"] = c.culture.value
        d["wardrobes"] = list(c.wardrobes)
        del d["prompts"]
        cats.append(d)
    return asdict(
        TaxonomyExport(
            version=TAXONOMY_VERSION,
            categories=cats,
            colours=list(COLOURS),
            patterns=list(PATTERNS),
            fabrics=list(FABRICS),
            embroidery=list(EMBROIDERY),
            seasons=list(SEASONS),
            fits=list(FITS),
            sleeves=list(SLEEVES),
            dress_codes=list(DRESS_CODES),
            occasions=list(OCCASION_FORMALITY),
        )
    )
