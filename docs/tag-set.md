# Tag set

The single source of truth is `ai-service/dripd_ai/taxonomy.py`. Run `python -m dripd_ai.export_taxonomy` after
changing it: that writes `app/assets/taxonomy.json`, and a test fails if the two drift apart. Category ids are
stored as text in the database, so adding a category needs no migration.

## Categories (67)

| Role | Western | Desi | Either |
|---|---|---|---|
| Top | T-shirt, shirt, office shirt, polo, Henley, waffle knit, top, blouse, sweater, hoodie | Kameez, kurta, kurti, short kurti, choli | |
| Bottom | Jeans, baggy jeans, trousers, baggy trousers, dress pants, chinos, shorts, skirt | Shalwar, churidar, cigarette pants, trouser (desi cut), sharara, gharara, lehenga skirt, dhoti shalwar | |
| One-piece | Dress, jumpsuit | Saree, anarkali, maxi, abaya | |
| Layer | Blazer, jacket, coat, cardigan | Waistcoat, prince coat, sherwani, shawl, chadar | |
| Drape | Scarf | Dupatta | Stole, hijab |
| Shoes | Trainers, loafers, oxfords, boots, heels | Khussa, Peshawari chappal, Kolhapuri | Sandals |
| Extra | Belt, tie | Jewellery set, topi, turban | Watch, bag, clutch |

Each category also lists which starting wardrobe (menswear, womenswear or both) shows it first, a default
formality, whether it has a long trailing hem (for the rain rule), and the text prompts FashionCLIP compares photos
against. Desi prompts describe the garment in plain English as well as naming it ("a shalwar, loose baggy pleated
trousers gathered at the ankle") because the model saw far fewer desi captions in training.

## Attributes on every item

| Field | Values | Filled by |
|---|---|---|
| Colours | 26 named colours, main colour first | Pixel clustering of the cut-out, not the model |
| Pattern | solid, striped, checked, floral, printed, paisley, geometric, polka dot, animal print, embroidered motif, block print, tie dye | FashionCLIP |
| Fabric | lawn, cotton, khaddar, karandi, linen, chiffon, silk, velvet, denim, wool, jersey, polyester, leather, suede, organza, net | FashionCLIP |
| Embroidery | none, light, heavy | FashionCLIP |
| Formality | 1-5 | Category default, +1 for heavy embroidery |
| Season | summer, monsoon, winter, spring/autumn | From fabric |
| Fit | slim, regular, relaxed, oversized | User |
| Sleeve | sleeveless, short, elbow, three-quarter, full | FashionCLIP (tops, one-pieces, layers) |
| Set | links the 2 or 3 pieces of a suit bought together | User ("each photo is one suit set") |
| Status | clean, laundry, archived | User |

Every field the AI fills shows its top three guesses in the review screen, so a correction is one tap. When the
user changes a guess, the app saves the AI's guess and the user's choice to `tag_corrections`: over time that is
our own labelled desi dataset.
