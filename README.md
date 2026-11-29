# SnapChef 📸🍳

Snap a photo of the ingredients you have on hand and get recipe suggestions you can actually make. SnapChef is a cross-platform **Flutter** app (iOS + Android).

> **Status:** feature-complete MVP, not yet deployed. Accounts, food
> preferences, photo ingredient capture, ranked recipe recommendations, and
> recipe authoring, community and bookmarks are implemented and tested.
> Still to do: the account-deletion screen, deploying the database and Edge
> Functions, and testing on physical devices. To connect your own keys, see
> **[docs/SETUP.md](docs/SETUP.md)**.

---

## ✨ What it does

1. **Snap** a photo of your ingredients (or pick one from your gallery).
2. SnapChef **detects** the ingredients, and you fix anything it got wrong.
3. You get **recipe suggestions** ranked by what you already have, filtered by
   your meal, cuisine, diet and allergen preferences, with a shopping list for
   anything missing.
4. You can write your own recipes, keep them private or **publish** them to
   the community, and save other people's recipes.

## 🛠 Tech stack

| Area | Choice |
|------|--------|
| Framework | Flutter (stable channel) |
| Language | Dart (`sdk: ^3.13.3`) |
| Platforms | iOS, Android |
| AI/vision | Google Gemini, called from a Supabase Edge Function (see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#ingredient-recognition)) |

## 🚀 Getting started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel)
- Xcode (for iOS) and/or Android Studio + SDK (for Android)
- Run `flutter doctor` and resolve any issues before building.

### Setup

```bash
git clone https://github.com/JoelMoyal/SnapChef.git
cd SnapChef
flutter pub get
```

### Run

Put your Supabase keys in `env.json` first; [docs/SETUP.md](docs/SETUP.md)
explains each key and how to set up the database and Edge Functions.

```bash
cp env.example.json env.json                  # then fill in your keys
flutter run --dart-define-from-file=env.json  # run with your keys
flutter run                                   # run against the team project
flutter run -d ios                            # force iOS (add -d android for Android)
```

### Common commands

```bash
flutter analyze             # static analysis (must be clean)
dart format .               # format code
flutter test                # run tests
flutter build apk           # Android release build
flutter build ios           # iOS release build
```

The Windows workspace also has a portable Flutter 3.47.8 SDK in ignored `tmp/`.
Use `./scripts/flutter.ps1 analyze --no-pub` or `./scripts/flutter.ps1 test --no-pub`
without changing your global PATH. See [local build verification](docs/BUILD_VERIFICATION.md)
for the checks performed and the remaining device/deployment limits.

## 📁 Project structure

```
lib/            # Dart application code
test/           # Widget & unit tests
android/        # Android host project
ios/            # iOS host project
.github/        # CI, issue/PR templates, CODEOWNERS, Dependabot
```

## 🤝 Contributing

Please read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. In short: branch off `main`, keep `flutter analyze` clean, format with `dart format`, and open a PR — CI will run analyze + tests automatically.

## 📄 License

[MIT](LICENSE) © Joel Moyal
