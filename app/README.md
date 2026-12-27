# Dripd app (Flutter)

Android and iPhone from one codebase. Phase 1: sign-up, onboarding and style quiz, add clothes by photo (in
batches, several pieces per selfie), closet grid with filters and laundry status, outfit builder, daily outfit
from weather and the phone calendar, wear calendar, and a morning reminder.

## Run

Needs Flutter 3.50+ and a running Supabase project and AI service (see the top-level README).

```bash
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://db.example.com \
  --dart-define=SUPABASE_ANON_KEY=<anon key> \
  --dart-define=AI_URL=https://ai.example.com
```

## Test

```bash
flutter analyze
flutter test
```

Tests use in-memory fakes for the database, the AI service and the phone (`test/fakes.dart`).

## Layout

| Folder | What |
|---|---|
| `lib/models/` | Items, outfits, profile, style settings, weather, the tag set |
| `lib/logic/` | Picking the day's dress code from the calendar, planning Today, closet filters |
| `lib/services/` | Supabase (`repo.dart`), the AI service (`ai_client.dart`), calendar, location and notifications (`device.dart`) |
| `lib/screens/` | One file per screen |
| `assets/taxonomy.json` | Generated from the AI service: don't edit by hand |

The app uses `package:material_ui` (Flutter's Material library, now a separate package). Third-party widget
packages that still import `package:flutter/material.dart` break inside it, so check before adding one.
