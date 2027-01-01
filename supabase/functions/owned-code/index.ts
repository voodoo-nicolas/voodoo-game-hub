// owned-code Edge Function entry point; the logic is in handler.ts. Unlike the other functions, "issue" is
// open to a caller who is not signed in (the app's public key as the bearer): serve() would refuse them.
// deno-lint-ignore-file no-explicit-any
import { createClient } from "npm:@supabase/supabase-js@2";
import { HttpError, json } from "../_shared/http.ts";
import handler from "./handler.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return json({});
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  try {
    const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    let body: any;
    try { body = await req.json(); } catch { throw new HttpError(400, "bad_json"); }
    if (!body || typeof body !== "object" || Array.isArray(body)) throw new HttpError(400, "bad_json");
    const jwt = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    const { data } = await db.auth.getUser(jwt);
    const uid = data?.user && (data.user as any).is_anonymous !== true ? data.user.id : "";
    return json(await handler({ body, uid, db }));
  } catch (e) {
    if (e instanceof HttpError) return json({ error: e.code, message: e.message, ...e.extra }, e.status);
    console.error(e);
    return json({ error: "internal" }, 500);
  }
});
