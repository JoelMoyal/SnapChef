# Setting up SnapChef

How to connect the app to a Supabase project, where each key goes, and how to
run it. Steps 1–3 happen once per Supabase project. If the team project is
already set up, skip to [Run the app](#4-run-the-app).

## The keys

| Key | What it's for | Where it goes | Secret? |
| --- | --- | --- | --- |
| `SUPABASE_URL` | Your Supabase project's API URL | `env.json` (app) | No |
| `SUPABASE_PUBLISHABLE_KEY` | Lets the app talk to Supabase; row-level security limits each user to their own data | `env.json` (app) | No. Never use the service-role key here |
| `GEMINI_API_KEY` | Ingredient recognition from photos ([Google AI Studio](https://aistudio.google.com/apikey)) | `supabase/functions/.env` → Supabase secrets | **Yes** |
| `RECIPE_CLEANUP_SECRET` | Lets the scheduled job delete photos of deleted recipes. Any long random string | `supabase/functions/.env` → Supabase secrets | **Yes** |

`env.json` and `supabase/functions/.env` are git-ignored. Only the
templates (`env.example.json`, `supabase/functions/.env.example`) are
committed. Without an `env.json`, the app uses the team project from
`lib/src/core/config/supabase_config.dart`.

You can find the URL and publishable key in the Supabase dashboard under
**Project Settings → API Keys**.

## 1. Database

In the Supabase dashboard, open **SQL Editor** and run these files from the
repository in this order:

1. `supabase/setup.sql`: profiles and sign-up trigger. **Only on a new
   project.** The team project already has it, so don't re-run it there.
2. `supabase/migrations/202611170001_recipes.sql`: recipes, bookmarks, photo
   storage and the account-deletion function.
3. `supabase/migrations/202611170002_recommendations.sql`
4. `supabase/seed.sql` and `supabase/seed_catalog.sql`: optional sample
   recipes. Without them, recommendations can only use recipes people
   publish. Both are safe to re-run.

Each migration runs once and stops before changing anything if the profile
setup is missing. `supabase/README.md` covers the recipe backend in detail.

## 2. Auth settings

Under **Authentication → Email Templates → Reset Password**, put the code in
the email, for example `Your SnapChef code is {{ .Token }}`. The app asks for
this code; a link alone won't work.

If **Confirm email** is on (Authentication → Sign In / Providers → Email),
new users see "check your email" before they can log in.

**Continue as guest** needs **Allow anonymous sign-ins** turned on
(Authentication → Sign In / Providers). Guests get a session without an email,
so scanning and recipes work for them, but their data is gone once they leave
guest mode. With the setting off, the button says guest mode isn't available.

## 3. Edge Functions

These need the [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started)
and your project ref, which is the `<ref>` in `https://<ref>.supabase.co`.

```bash
cp supabase/functions/.env.example supabase/functions/.env
# fill in GEMINI_API_KEY and RECIPE_CLEANUP_SECRET, then:
supabase login
supabase secrets set --env-file supabase/functions/.env --project-ref <ref>
supabase functions deploy detect-ingredients --project-ref <ref> --use-api
supabase functions deploy delete-account --project-ref <ref> --use-api
supabase functions deploy cleanup-recipe-photos --project-ref <ref> --use-api
```

Deploy `detect-ingredients` as shown. Don't add `--no-verify-jwt`, because
only signed-in users may call it. `supabase/config.toml` turns off the
gateway check for the other two, which authenticate requests themselves.

To clear out photos of deleted recipes, schedule a `POST` to
`cleanup-recipe-photos` every few minutes with the header
`Authorization: Bearer <RECIPE_CLEANUP_SECRET>`, for example with a Supabase
cron job. Recipes work without it; leftover photos just stay in storage
longer.

## 4. Run the app

```bash
flutter pub get
cp env.example.json env.json   # fill in SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY
flutter run --dart-define-from-file=env.json
```

Without `env.json`, a plain `flutter run` uses the team project.

To try the app before `detect-ingredients` is deployed, set `STUB_DETECTION`
to `true` in `env.json`. Every photo then "finds" the same few ingredients.
Sign-in, preferences, recipes and recommendations still use Supabase.

Camera and photo-library access only work fully on a physical device. In the
iOS simulator, use **Choose photo**.

## 5. Check it works

1. Sign up, log in and set some food preferences under **Account**.
2. On **Ingredients**, take or choose a photo (or type `eggs, tomatoes,
   onion`), fix the list, then tap **Find recipes**.
3. Recommendations list the best matches first. Open one to see what you
   have and what's missing, copy the shopping list, and save it.
4. On **Recipes**, create a private recipe and a published one. A second
   account sees only the published one under **Community**.

## Checks before a pull request

```bash
dart format --set-exit-if-changed .
flutter analyze
flutter test
# Recipe database rules (needs Node):
npm install --prefix tmp/database-check --no-save --package-lock=false @electric-sql/pglite@0.5.16
node supabase/tests/database.test.mjs
# Edge Functions (needs Deno):
deno test supabase/functions/detect-ingredients
```
