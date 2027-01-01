// owned-code: "I bought this game in its own app" carried to a hub account by a code, for a player who is
// not signed in there (owner 2026-12-31, docs/BILLING.md "Owned games"). Signed in inside the paid app, no
// code is needed: the app sends its purchase to purchase-verify itself.
//
// POST { action: "issue", product_id: "<a standalone app's unlock>", token: "<its Play purchase token>" }
//   no sign-in needed: the purchase, checked with Google, is the proof.
//   -> { code }   the same code again for the same purchase
// POST { action: "redeem", code }      signed in (the hub)
//   -> { game, status }   the caller now owns the game (store_entitlements kind 'solo'); status = store_status()
// Errors: bad_product, bad_token, pending, not_purchased, bad_code, code_used (on another account),
// token_in_use (that purchase already belongs to another account), unauthorized.
// A code works for ONE account, for good; a refund revokes the entitlement (play-rtdn, by the token).
// deno-lint-ignore-file no-explicit-any

import { type Db, HttpError, must } from "../_shared/http.ts";
import { googlePlayApi, type PlayApi, PlayNotFound } from "../_shared/play.ts";
import { saveProduct, SOLO_PRODUCTS, statusFor } from "../_shared/store.ts";

// No 0/O, 1/I/L: the code is read off one screen and typed into another.
const ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";

export function newCode(rand: (n: number) => Uint8Array = (n) => crypto.getRandomValues(new Uint8Array(n))): string {
  const b = rand(10);
  let s = "";
  for (let i = 0; i < 10; i++) s += ALPHABET[b[i] % ALPHABET.length];
  return s.slice(0, 5) + "-" + s.slice(5);
}

export interface CodeCall { body: Record<string, any>; uid: string; db: Db }

export function makeHandler(play: (pkg?: string) => PlayApi) {
  return async ({ body, uid, db }: CodeCall): Promise<unknown> => {
    const action = String(body.action ?? "");
    if (action === "issue") {
      const productId = String(body.product_id ?? "");
      const token = String(body.token ?? "");
      const solo = SOLO_PRODUCTS[productId];
      if (!solo) throw new HttpError(400, "bad_product");
      if (token.length < 8 || token.length > 4000) throw new HttpError(400, "bad_token");
      const had = must(await db.from("store_owned_codes").select("*").eq("purchase_token", token)) as any[];
      if (had?.length) return { code: had[0].code };
      let p;
      try { p = await play(solo.pkg).getProduct(productId, token); }
      catch (e) { if (e instanceof PlayNotFound) throw new HttpError(400, "bad_token"); throw e; }
      if (p.purchaseState === 2) throw new HttpError(402, "pending");
      if (p.purchaseState !== 0) throw new HttpError(402, "not_purchased");
      const code = newCode();
      must(await db.from("store_owned_codes").insert({
        code, product_id: productId, game: solo.game, purchase_token: token, order_id: p.orderId ?? null,
        created_at: new Date().toISOString(), redeemed_by: null, redeemed_at: null,
      }));
      return { code };
    }
    if (action === "redeem") {
      if (!uid) throw new HttpError(401, "unauthorized");
      const code = String(body.code ?? "").trim().toUpperCase();
      const rows = must(await db.from("store_owned_codes").select("*").eq("code", code)) as any[];
      if (!rows?.length) throw new HttpError(400, "bad_code");
      const row = rows[0];
      if (row.redeemed_by && row.redeemed_by !== uid) throw new HttpError(409, "code_used");
      const owned = must(await db.from("store_entitlements").select("*").eq("purchase_token", row.purchase_token)) as any[];
      if (owned?.some((r) => r.user_id !== uid)) throw new HttpError(409, "token_in_use");
      const solo = SOLO_PRODUCTS[row.product_id];
      if (!solo) throw new HttpError(400, "bad_code");
      // Ask Google again: the purchase may have been refunded since the code was given out.
      let p;
      try { p = await play(solo.pkg).getProduct(row.product_id, row.purchase_token); }
      catch (e) { if (e instanceof PlayNotFound) throw new HttpError(400, "bad_code"); throw e; }
      if (p.purchaseState !== 0) throw new HttpError(402, "not_purchased");
      await saveProduct(db, play(solo.pkg), uid, row.product_id, row.purchase_token, p);
      must(await db.from("store_owned_codes").update({ redeemed_by: uid, redeemed_at: new Date().toISOString() }).eq("code", code));
      return { game: solo.game, status: await statusFor(db, uid) };
    }
    throw new HttpError(400, "bad_action");
  };
}

export default makeHandler(googlePlayApi);
