// Lists the food ingredients in a photo for the ingredient scanner. See
// handler.ts for the request format and docs/ARCHITECTURE.md for deploying.
//
// Only signed-in users can call it: the handler checks the caller's session
// with Supabase Auth, because the platform's JWT check also lets through
// requests that carry just the app's publishable key. Photos are passed to the
// vision model and never stored.

import { supabaseSessionCheck } from "./auth.ts";
import { createGeminiDetector } from "./gemini.ts";
import { createHandler } from "./handler.ts";

const apiKey = Deno.env.get("GEMINI_API_KEY");
const publishableKey = JSON.parse(
  Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") ?? "{}",
).default ?? Deno.env.get("SUPABASE_ANON_KEY") ?? "";

Deno.serve(
  createHandler(
    apiKey
      ? createGeminiDetector({
        apiKey,
        model: Deno.env.get("GEMINI_MODEL") ?? "gemini-3.5-flash-lite",
      })
      : null,
    supabaseSessionCheck(Deno.env.get("SUPABASE_URL") ?? "", publishableKey),
  ),
);
