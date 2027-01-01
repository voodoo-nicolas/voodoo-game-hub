# Billing: products to create in Play Console

Source of truth for the ids: `scripts/common/config.gd` (`STORE_*`). The server
(`supabase/functions/_shared/store.ts`) and `tools/hub.py` carry copies;
`python tools/hub.py check` fails if they differ. The full list for Play
Console: `python tools/hub.py products` → `builds/play_products.csv`.

All products are **auto-renewing subscriptions** (since 2026-11-19; the old
one-time $0.99 game purchases and `hub_all` were never live).

| Product id | Base plan | Price | Offers |
|---|---|---|---|
| `hub_monthly` | `monthly` (auto-renewing, 1 month) | USD 4.99 | One offer for new subscribers: **15-day free trial**, then **USD 2.99/month for 3 billing periods**, then USD 4.99 (owner 2026-12-15; the trial was 7 days) |

**Two tiers (owner 2026-12-23, app 0.53.0).** The hub sells one thing: the hub subscription.
- **Free tier**: the whole game for everyone, no account, no trial. Every public game not listed below.
- **Standalone tier** (manifest `"tier": "standalone"`, 12 games: `hub.py` `STANDALONE_TIER`, from the tracker's Tier
  column): a demo for everyone, the full game with the subscription. The game locks itself: `HomeKit.demo("<id>")` asks
  (`Store.demo` in the hub, `solo.gd` in the game's own app), `home.open_full("<id>")` opens the card.
- `python tools/hub.py tiers` compares the manifest with this; `--apply` writes it. **Live once pushed**: publish the
  12 demo packs first. Apps older than 0.53.0 ignore `tier` and keep the old door (3-day trial, then the paywall).
- Retired: `game_<id>_monthly` at $1/month and our 3-day trials. On 2026-12-24 the server held no paid subscription at
  all (29 grants, no single-game purchase). The code still honours both if one turns up (states `owned`, `trial`).
- Free access without paying: the server's `store_comp` list (`store_status` answers `hub`), also Google's reviewer way in.
- Play package: `com.viral.gamehub` (Config.PLAY_PACKAGE; Edge Function env `PLAY_PACKAGE_NAME`).

## In the app
- Paywall: price, trial length, trial end date, "Renews monthly. Cancel any time in Google Play.", **Restore purchases**.
- Options → ⭐ Membership: status, Manage subscription, **Restore purchases** (shown while the store is switched on).
- Restore = query Google Play for this account's subscriptions → each token goes to `purchase-verify` → Supabase entitlements re-synced → hub redraws.
- The whole store stays off until the manifest says `"store": {"enabled": true}`.

- Audit 2026-12-15: while the store is on, the app quietly asks Play for the player's purchases at launch, on every resume and after sign-in (`StoreBilling.sync_quietly`), so a purchase that finished while the app was closed (a pending payment paid later) still reaches `purchase-verify`, which acknowledges it (Play refunds purchases not acknowledged within 3 days). Tokens already confirmed are cached in `user://store.json` (`verified`) and not sent again.

## Steps for you in Play Console
1. Monetize → Subscriptions → create `hub_monthly`, base plan `monthly`, USD 4.99, then the offer (free trial 15 days + intro USD 2.99 × 3 periods, eligibility: new customers). (Owner 2026-12-15; the trial was 7 days.)
2. If any `game_<id>_monthly` product exists: deactivate it once app 0.53.0 is the one in production.
3. License testers + closed testing track; server go-live steps in `docs/monetization/LAUNCH_CHECKLIST.md`.

## One-time items (owner 2026-12-31): chess sets
The hub app also sells **in-app products bought once** (non-consumable, NOT subscriptions). First and so far only:
the sets of Chess 3D. **The subscription does not include them** (owner: "subscribers do NOT get all sets").

| Product id | Type | What | Price |
|---|---|---|---|
| `chess_set_<set id>` | in-app product, one-time, non-consumable | one set of Chess 3D (`games/chess_3d/sets/<set id>/`) | OPEN (owner; the app shows what Play reports) |

- The id is built from the set's folder name (`chess_3d_sets.gd` `sku()`); `hub.py check` refuses an id Play would not take.
  One product in Play Console per set that has a `{"type": "purchase"}` entry. `python tools/hub.py products` lists them.
- Buying: `Store.buy_item(id)` → Play → `purchase-verify` checks the token with Google, acknowledges it and stores a
  `store_entitlements` row of kind `item` (no expiry). `store_status` then lists it on every device of that account.
- A refund: Google tells `play-rtdn` (voided purchase) → the row is `revoked` → the next `store_status` no longer lists
  it → Chess 3D locks the set again and goes back to the basic set.
- PC test: `HUB_STORE=1 HUB_FAKE_BILLING=1` gives the item at once, on that PC only.
- Apps older than the release that carries `Store.buy_item` show "Buy it in the Google Play version" and sell nothing.
- **For you**: create each product in Play Console (hub app) when its set goes public; run
  `supabase/migrations/20270101000000_store_items.sql`; deploy `purchase-verify`, `play-rtdn`, `owned-code`, `delete-account`.

## Owned games (owner 2026-12-31): "free if you own <Game>"
A chess set built on one of our games can be free for players who BOUGHT that game. Bought means its own Play app's
full version (below); a subscriber does not count (owner), and neither does an installed app.
- **Signed in inside the paid app** with the hub account: `solo.gd` sends the purchase once to `purchase-verify`
  (`Store.report_purchase`), which checks it with Google in THAT app's package and stores a row of kind `solo` with
  the game's id. Nothing else is needed.
- **Not signed in there**: the unlock card shows "Code for <hub>" once the game is bought. Our server
  (`owned-code`, action `issue`) checks the purchase with Google and gives a code like `K7M2Q-9XWTB`. Typed into the hub
  (Chess 3D > Sets > I have a code; `Store.redeem_code`), it marks the game as owned on that account. One purchase =
  one code = one account, for good. Codes are in `store_owned_codes` (no player can read the table).
- The hub's `Store.owns_game(id)` is true for a live row of kind `solo` (or `game`, the retired single-game subscription).
  It opens nothing in the hub but what a game asks it for (today: a chess set). The standalone-tier demo of that game
  in the hub stays a demo; whether owning the app should open the hub copy too is not decided.
- A refund of the app's purchase revokes the row, if that app's Play Console sends its notifications to the same
  Pub/Sub topic as the hub (`play-rtdn`). **For you**: set that per standalone app (Monetization setup > Real-time
  developer notifications), and give the service account access to each standalone app in Play Console
  (Users and permissions: "View financial data" + "Manage orders and subscriptions").
- The product list lives in `_shared/store.ts` `SOLO_PRODUCTS` (a copy of `Config.SOLO`; `hub.py check` compares).

## Standalone apps (2026-12-23): separate Play apps, separate products
A standalone app (docs/STANDALONE_PLAN.md) sells ONE **in-app product, bought once** (not a subscription), in its own
Play Console entry. Ids: `scripts/common/config.gd` `SOLO` (copy in `tools/hub.py` `STANDALONE`).

| Play app (package) | Product id | Type | Price (owner) |
|---|---|---|---|
| Ink Ninja (`com.viral.inkninja`) | `inkninja_unlock` | in-app product, one-time, non-consumable | USD 3.99 |
| IQ Test (`com.viral.iqtest`) | `iqtest_unlock` | in-app product, one-time, non-consumable | USD 2.99 (owner 2026-12-26; was 4.99) |

- The app shows the price Play reports; the number above lives in Play Console only.
- The purchase is confirmed (acknowledged) from the app; nothing goes through `purchase-verify` and nothing is stored
  on our server. Restore = Play's list of this Google account's purchases.
  **Since 2026-12-31** (next app release): signed in with the hub account, the app also tells the server once, so the
  hub knows the game is owned ("Owned games" above). The unlock itself still needs no server.
- Hub subscribers: signed in, the app reads the hub's `store_status` and opens the full game while the subscription is live.
