# Architecture & folder layout

SnapChef is organized **by feature** so the three workstreams can work in
parallel without stepping on each other. State management is **Riverpod**.

```
lib/
  main.dart                     # starts the app, wraps it in ProviderScope
  src/
    app.dart                    # MaterialApp + bottom-nav shell (one tab per feature)
    theme.dart                  # shared colors/typography
    core/                       # shared code used by every feature
      models/                   # shared data models (e.g. Ingredient)
      repositories/             # shared repository interfaces
    features/
      accounts/                 # Owner: Hetal — auth & preferences
      ingredients/              # Owner: Joël  — capture & recommendations
      recipes/                  # Owner: Newton — authoring & community
```

## The pattern (copy this per feature)

Each feature uses three layers:

- `data/` — repository **interface** + implementation (start with a stub).
- `application/` — Riverpod providers (state + wiring).
- `presentation/` — widgets/screens that `ref.watch(...)` the providers.

The `ingredients` feature is a worked example:

- `data/ingredient_repository.dart` — `IngredientRepository` interface +
  `StubIngredientRepository`; `supabase_ingredient_repository.dart` is the
  real implementation, and `photo_picker.dart` wraps the camera and photo
  library behind a `PhotoPicker` interface.
- `application/ingredient_providers.dart` — providers choosing those
  implementations; `ingredient_scan_controller.dart` — a `Notifier` holding
  the editable ingredient list and the state of the current scan.
- `presentation/ingredients_screen.dart` — a `ConsumerStatefulWidget` that
  watches the controller and renders each scan state: analyzing, found,
  nothing found, failed with retry, and permission denied.

## Ingredient recognition

Photos never go straight from the app to the vision model. The app sends a
resized photo to the `detect-ingredients` Supabase Edge Function
(`supabase/functions/detect-ingredients/`), which asks Google Gemini for the
ingredients and returns their names:

- The Gemini API key is an Edge Function secret, never in the app.
- Only signed-in users can call the function. It checks the caller's session
  with Supabase Auth itself, because the platform's JWT check also lets
  through requests that carry only the app's publishable key. Keep that check
  on anyway (don't deploy with `--no-verify-jwt`).
- Photos are not stored by the function or by Gemini (`store: false`).
- `gemini.ts` is the only provider-specific file. Swapping models or
  providers doesn't touch the app.

Deploying needs access to the team Supabase project and a key from
[Google AI Studio](https://aistudio.google.com/apikey):

```bash
supabase secrets set GEMINI_API_KEY=<key> --project-ref wlopsesyhmfcuwxoesja
supabase functions deploy detect-ingredients --project-ref wlopsesyhmfcuwxoesja --use-api
```

The model defaults to `gemini-3.5-flash-lite`; set a `GEMINI_MODEL` secret to
change it. Run the function's tests with
`deno test supabase/functions/detect-ingredients`. To try the app without the
function, run `flutter run --dart-define=STUB_DETECTION=true`, which returns
the same few ingredients for any photo.

## Recommendations

"Find recipes" saves the confirmed ingredient list, and
`RecommendationsScreen` ranks published recipes against it:

- `data/recommendation_repository.dart` loads published recipes (the
  SnapChef catalog plus community recipes) from the `recipes` table.
- `application/recommendation_engine.dart` is pure Dart and unit-tested. It
  compares names with `Ingredient.keyFor`, so "Tomatoes" covers "tomato". It
  drops recipes that clash with the user's meal types, cuisines, diets or
  allergens, and needs at least one ingredient the user has. Results are
  ordered by fewest missing, then most matched, then title.
- `application/recommendation_providers.dart` recomputes when the
  ingredients, preferences or the pantry-staples switch change.

Ranking runs in the app rather than in the `recommend_recipes` SQL function
so names match the same way as on the ingredient list. That function only
trims and lowercases names, so "tomatoes" won't match "tomato" there. Move
ranking to the database if the published catalog grows past a few thousand
recipes.

## Branding

The logo and palette come from the SnapChef brand sheet. The palette is
orange `#FF7A00`, light orange `#FFA24D`, green `#34C759` and background
`#FAFAFA`, defined in `BrandColors` in `lib/src/theme.dart`.
`branding/generate.py` draws the logo as vector shapes and writes every icon
from them: the iOS and Android app icons (including Android's adaptive and
themed icons), both launch screens, and the in-app logo
(`assets/branding/snapchef_icon.png`). To change the logo, edit the script
and run `python3 branding/generate.py`. Don't edit the PNGs by hand.

## Rules of thumb

- UI depends on **interfaces**, never on a concrete data source. Swap the stub
  for Firebase later without touching screens.
- Shared types go in `core/`; feature-specific types stay in the feature.
- Keep providers small and testable; override them in tests with fakes.
