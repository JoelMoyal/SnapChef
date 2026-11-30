/** Resolves true when the request carries a signed-in user's session. */
export type SessionCheck = (req: Request) => Promise<boolean>;

/**
 * Asks Supabase Auth who the bearer token belongs to. The platform's JWT check
 * isn't enough on its own: with the new API keys, a request that carries only
 * the app's publishable key reaches the function as an anonymous caller.
 */
export function supabaseSessionCheck(
  supabaseUrl: string,
  publishableKey: string,
  send: typeof fetch = fetch,
): SessionCheck {
  return async (req) => {
    const token = req.headers.get("authorization")?.match(/^Bearer (.+)$/i)
      ?.[1];
    if (!token) return false;
    try {
      const res = await send(`${supabaseUrl}/auth/v1/user`, {
        headers: { authorization: `Bearer ${token}`, apikey: publishableKey },
        signal: AbortSignal.timeout(10_000),
      });
      if (!res.ok) {
        await res.body?.cancel();
        return false;
      }
      const user = await res.json();
      return typeof user?.id === "string";
    } catch {
      return false;
    }
  };
}
