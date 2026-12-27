# Licences of what Dripd uses

Every piece below allows commercial use as far as each project's own page shows. **Model weights have their own
licences, separate from the code that runs them: confirm each before the store launch**, and re-check when you
change a model.

| Piece | Used for | Licence | Status |
|---|---|---|---|
| Flutter, Dart packages `http`, `image_picker`, `flutter_local_notifications`, `device_calendar` | App | BSD-3 / Apache 2.0 | OK |
| `material_ui`, `provider`, `geolocator`, `flutter_timezone`, `timezone`, `intl`, `supabase_flutter` | App | BSD-3 / MIT / Apache 2.0 | OK |
| Supabase (self-hosted), Postgres, pgvector | Database, login, file storage | Apache 2.0 / PostgreSQL | OK |
| FastAPI, Uvicorn, Pydantic, httpx, PyJWT, NumPy, Pillow | AI service | MIT / BSD / HPND | OK |
| rembg | Runs the background-removal model | MIT | OK |
| BiRefNet (`birefnet-general` ONNX, downloaded from rembg's GitHub releases) | Background removal | MIT | Weights MIT per the BiRefNet repo: confirm |
| Florence-2 (`florence-community/Florence-2-large`, Microsoft's weights for Transformers' built-in Florence-2) | Finding several garments in one selfie | MIT | Model card: MIT (checked 27 Dec 2026) |
| FashionCLIP (`patrickjohncyh/fashion-clip`) | Tags and embeddings | MIT | Model card: MIT (checked 27 Dec 2026). It was fine-tuned on Farfetch product data; have a lawyer read the card before launch. Alternative: Marqo FashionSigLIP, model card Apache 2.0 |
| Transformers, PyTorch, timm | Run the models | Apache 2.0 / BSD | OK |
| MET Norway Locationforecast | Weather | Data CC BY 4.0 | OK with credit ("Weather data from MET Norway", shown on Today and in Settings) and an identifying User-Agent |

## Deliberately not used

| Not used | Why |
|---|---|
| rembg's default model, and BRIA RMBG-2.0 | BRIA's weights need a paid licence for commercial use. The AI service refuses to start with a BRIA model. |
| Open-Meteo's free API | Non-commercial use only |
| Ultralytics YOLO | AGPL: would force us to open-source the service |
| `table_calendar` | Licence is fine, but it still uses Flutter's old built-in Material library and breaks with `material_ui`; the app draws its own month grid |
| Open-source virtual try-on models | Most are non-commercial; try-on waits until a commercial one exists |
| Firebase Cloud Messaging (for now) | The morning reminder is scheduled on the phone, so it needs no server or Firebase project. Add FCM when the server needs to send pushes. |
