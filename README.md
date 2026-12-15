<p align="center">
  <img src="docs/media/logo.png" width="220" alt="SnapChef app icon: a chef's hat with a camera lens on an orange background">
</p>

<h1 align="center">SnapChef</h1>

<p align="center">
  <a href="https://github.com/JoelMoyal/SnapChef/actions/workflows/ci.yml"><img src="https://github.com/JoelMoyal/SnapChef/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
  <a href="https://github.com/JoelMoyal/SnapChef/actions/workflows/database.yml"><img src="https://github.com/JoelMoyal/SnapChef/actions/workflows/database.yml/badge.svg?branch=main" alt="Database checks status"></a>
  <img src="https://img.shields.io/badge/Flutter-iOS%20%7C%20Android-02569B?logo=flutter&logoColor=white" alt="Flutter for iOS and Android">
  <img src="https://img.shields.io/badge/Supabase-3FCF8E?logo=supabase&logoColor=white" alt="Supabase">
  <img src="https://img.shields.io/badge/Google%20Gemini-8E75B2?logo=googlegemini&logoColor=white" alt="Google Gemini">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-FF7A00" alt="MIT license"></a>
</p>

<p align="center">
  <a href="#-see-it-in-action"><b>Demo</b></a> ·
  <a href="#-features"><b>Features</b></a> ·
  <a href="#-how-it-works"><b>How it works</b></a> ·
  <a href="#-get-started"><b>Get started</b></a> ·
  <a href="#-under-the-hood"><b>Under the hood</b></a> ·
  <a href="#-team"><b>Team</b></a>
</p>

<p align="center">
  <img src="docs/media/banner.png" width="100%" alt="Snap your ingredients, get recipes you can cook tonight. Three iPhone screens show a photo of vegetables being scanned for ingredients, ranked recipe ideas, and a recipe page.">
</p>

<br>

## 🎬 See it in action

<p align="center">
  <img src="docs/media/demo.gif" width="360" alt="Animated walkthrough. A photo of vegetables becomes an ingredient list, the list becomes ranked recipe ideas, a recipe page shows what is missing, and the recipe library is searched and filtered.">
</p>

**From a photo of your fridge to tonight's dinner in under a minute.**

1. **Snap** your fridge, pantry or groceries, or pick a photo from your library.
2. **Check** the list. Google Gemini names what it sees. Rename or remove anything it got wrong, or type ingredients yourself.
3. **Cook.** Recipes you can make right now come first, then ones that need only a few extras. Salt, pepper, oil and water are assumed.
4. **Shop** for the rest. Every ingredient is marked *You have*, *Missing* or *Pantry*, and the missing ones copy to a shopping list in one tap.
5. **Share.** Write your own recipes, keep them private or publish them to the community, and save other people's.

Your diet, allergens and favorite cuisines shape every suggestion.

> [!TIP]
> **Try it in minutes, no keys needed.** `flutter run -t tool/design_preview.dart` opens the full app with sample recipes. See [Get started](#-get-started).

## ✨ Features

<p align="center">
  <img src="docs/media/screens.png" width="100%" alt="Six SnapChef screens: 1, a photo being scanned for ingredients; 2, the ingredient list after a scan, with 9 ingredients added from the photo; 3, recipe ideas split into Ready to cook and With a few extras; 4, a recipe page marking each ingredient You have, Missing or Pantry; 5, the recipe library with search and filters; 6, food preferences with diets and allergens.">
</p>

| Feature | What you get |
|---|---|
| 📸 **Ingredients from a photo** | Take a photo or choose one. Gemini lists what it sees, and you fix the list before searching. Your list is saved to your account. |
| 🍳 **Recipes ranked by what you have** | Fewest missing ingredients first. Loose name matching, so *Tomatoes* covers *tomato*. Pantry staples can be switched on or off. |
| 🛒 **Know what's missing** | Each ingredient shows *You have*, *Missing* or *Pantry*. Copy a shopping list of what's missing. |
| 🥗 **Diet and allergen aware** | Vegetarian, vegan, pescatarian, gluten-free, dairy-free, keto and paleo. Nine common allergens plus your own list of foods to avoid. Meal types and favorite cuisines. |
| ✍️ **Write and publish recipes** | Title, meal type, cuisine, ingredients with units, steps, a photo, declared allergens and dietary tags. Keep it private or publish it, then edit or delete it later. |
| 🔎 **Browse, search and save** | A starter catalog of 34 SnapChef recipes plus community recipes. Search, filter by meal type and cuisine, and save favorites. |
| 👤 **Accounts that respect you** | Email sign-up or guest mode, password recovery, a session that survives restarts, and account deletion with a confirmation step. |
| 📱 **At home on both platforms** | Cupertino styling on iOS and Material 3 on Android from one Flutter codebase. |

## 🧠 How it works

```mermaid
flowchart LR
    photo["📸 Photo"] -->|resized on device| fn["detect-ingredients<br/>Supabase Edge Function"]
    fn -->|"photo, not stored"| gemini["Google Gemini"]
    gemini -->|ingredient names| fn
    fn --> list["✏️ Your ingredient list<br/>(you can edit it)"]
    list --> engine["🍳 Recommendation engine<br/>pure Dart, runs in the app"]
    db[("Supabase Postgres<br/>recipes and preferences")] --> engine
    engine --> ready["Ready to cook"]
    engine --> extras["With a few extras"]
```

**Ranking.** A recipe is shown only if you have at least one of its ingredients and it fits your meal types, cuisines, diet and allergens. Results are ordered by fewest missing ingredients, then most matched, then title. The engine is plain Dart with unit tests, and it matches names the same way as the ingredient list does.

**Privacy and security, by design**

- 🔑 The Gemini API key is a server secret. It is never shipped in the app.
- 🔒 Only signed-in users can call the detector. The function checks the session with Supabase Auth itself.
- 🗑️ Photos are not stored by the function or by Gemini.
- 🛡️ Row-level security is on for every table, so each user can reach only their own private data.
- 🧹 Deleting your account removes your profile, preferences and saved recipes through a function that checks who is asking. Published recipes stay up without your name, and unused recipe photos are cleaned up by a background job.

More detail in **[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)**.

## 🚀 Get started

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel) and Xcode or Android Studio. Run `flutter doctor` and fix anything it reports.

### Try it with sample data, no keys needed

```bash
git clone https://github.com/JoelMoyal/SnapChef.git
cd SnapChef
flutter pub get
flutter run -t tool/design_preview.dart
```

This runs the whole app with sample recipes and stand-in services. It never connects to Supabase.

### Run it with your own backend

```bash
cp env.example.json env.json                  # add your Supabase URL and publishable key
flutter run --dart-define-from-file=env.json
```

**[docs/SETUP.md](docs/SETUP.md)** walks through each key, the database, auth settings and the Edge Functions. Without `env.json`, a plain `flutter run` uses the team's project.

### Run the same checks as CI

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

The database rules and Edge Function checks are in [docs/SETUP.md](docs/SETUP.md#checks-before-a-pull-request).

<details>
<summary>Building on Windows</summary>

The Windows workspace has a portable Flutter 3.47.8 SDK in the ignored `tmp/` folder. Use `./scripts/flutter.ps1 analyze --no-pub` or `./scripts/flutter.ps1 test --no-pub` without changing your global `PATH`. See [local build verification](docs/BUILD_VERIFICATION.md) for the checks performed.

</details>

## 🔧 Under the hood

| Layer | Built with |
|---|---|
| **App** | Flutter and Dart, with Riverpod for state. Adaptive UI: Cupertino on iOS, Material 3 on Android. |
| **Backend** | Supabase: Auth, Postgres with row-level security, Storage for recipe photos, and Edge Functions on Deno. |
| **AI** | Google Gemini (`gemini-3.5-flash-lite` by default), called only from the backend. The model sits behind one file, so it can be swapped without touching the app. |
| **Quality** | GitHub Actions on every pull request: formatting, static analysis and the Flutter test suite, plus database migrations and access rules tested against embedded Postgres (PGlite), and Deno type and format checks for the functions. |

### Project layout

```
lib/
  src/
    app.dart              # app shell: Ingredients, Recipes and Account tabs
    theme.dart            # brand colors and typography
    core/                 # shared models, widgets and config
    features/
      accounts/           # sign-in, food preferences, account deletion
      ingredients/        # photo capture, ingredient list, recommendations
      recipes/            # catalog, authoring, community, saved recipes
  recipes/                # recipe data access
supabase/
  migrations/             # tables, access rules, storage
  functions/              # detect-ingredients, delete-account, cleanup-recipe-photos
  tests/                  # database rule tests, run in CI
test/                     # widget and unit tests
tool/design_preview.dart  # the app with sample data
```

Each feature is split into `data/` (repositories), `application/` (Riverpod providers) and `presentation/` (screens), so the three workstreams could move in parallel.

### Docs

- [Architecture](docs/ARCHITECTURE.md): layers, ingredient recognition and ranking
- [Setup](docs/SETUP.md): keys, database, auth and Edge Functions
- [Backend notes](supabase/README.md): applying migrations and deploying functions
- [Implementation plan](docs/IMPLEMENTATION_PLAN.md): scope, phases and decisions

## 👥 Team

SnapChef was built by three students as the final project for CMPE 131.

| Member | Built |
|---|---|
| **[Joël Moyal](https://github.com/JoelMoyal)** | Photo capture, ingredient recognition and recommendations |
| **[Hetal Halani](https://github.com/hetalhalani)** | Accounts, sign-in and food preferences |
| **[Newton Tran](https://github.com/pringlessingles)** | Recipe authoring, community and the recipe database |

**Status:** feature-complete MVP. Not yet on the App Store or Google Play.

## 🤝 Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. In short: branch off `main`, keep `flutter analyze` clean, format with `dart format`, and open a PR. CI runs the checks automatically.

## 📄 License

[MIT](LICENSE) © Joel Moyal
