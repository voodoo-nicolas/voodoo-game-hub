# IQ Test standalone (Google Play, `com.viral.iqtest`)

State 2026-12-23: built on PC, **not uploaded** (chat does the Play Console steps on the owner's word).
**Not phone-tested.** Rules: STANDARDS §21. Build notes: `docs/claude/build-ship.md` "Standalone apps".
Game id stays `voodoo_iq` (pack, server, saves); the app is "IQ Test".

## Decisions (owner, 2026-12-23)
| What | Value |
|---|---|
| Play app | "IQ Test", package `com.viral.iqtest`, Game, Free |
| Free | the leaderboards; every practice test; ONE ranked 15-minute test over all sections per account; one ranked 2-minute Speed Round a day |
| Paid | every other ranked test (single sections, 5 / 30 / 60 minutes, no time limit, the other Speed Round lengths, and the free ones again) |
| Unlock | ONE-TIME in-app product. **Product id `iqtest_unlock` and the price are Claude's proposal, NOT yet confirmed by the owner** (the id is permanent once created in Play Console) |
| Hub subscribers | everything open while subscribed (sign in with the hub account) |
| Ads | none. One first-party door to the hub ("More games →" on Home; repeated on the unlock card) |
| Play Games Services | no |
| Version | 1.0.0, version code 1 |

## Go / no-go (skill §1)
Content depth 5 (90+ question types, adaptive) · replay 4 (rankings, daily Speed Round, medals) · art identity 3 ·
competition 2 (many free IQ apps) · polish gap 4 · policy risk 3 (see "Policy") = **21 / 30: go**.

## What is different from Ink Ninja
- **An account and a connection are required to take any test.** Tests are made and scored on the server (the
  referee), so "works offline" does not apply: offline the app opens, shows Home, Options and the saved stats, and
  says it needs a connection. The listing says so.
- The first screen offers "Sign in or create an account" (opens the app's account screen). A profile (nickname,
  birth month and year, country) is asked before the first test, as in the hub.
- Portrait only (as in the hub). Android back: test -> pause card -> Home -> leaves the app.

## The free rules (game code, `voodoo_iq_game.gd` "STANDALONE APP")
- Decided per start: practice = free; ranked IQ, all sections, 15 min = "once"; ranked Speed Round, 120 s =
  "daily"; any other ranked start = paid. A locked start opens the unlock card and never reaches the server.
- A free test counts as used when it starts; if the server saved nothing (dropped), it comes back.
- Kept in `user://voodoo_iq_free.json` per account id. **On the phone only: reinstalling the app or clearing its
  data gives the free test again.** Closing that needs a server check (a change to `session-start`): not built,
  ask the owner first.
- A new player's first Start is the free test (15 min, ranked), not a locked one. The setup line under Start shows
  🔒 when the chosen test needs the full version; Options says what is free and what is used.
- The unlock card: title, what the purchase opens, "Unlock the full game · <Play's price>", "One payment...",
  Restore purchase / hub member sign-in / More games, the free line, then Practice ▶ and Later.
- Options has the account section (sign in / out, delete my account, restore purchase, privacy policy).

## Shareable result
The result screen has "📤 Share my result": one line of text ("My IQ Test result: 112. Can you beat me?" + the
app's Play link). On Android it opens the phone's share sheet (through the engine's Java bridge); the text is also
put on the clipboard. **The share sheet is untested (no phone run).** It is text, not a picture card.

## Hub-subscriber unlock
Same as Ink Ninja (`Solo.unlocked()` asks the hub's `store_status` for the signed-in account; switch
`Config.SOLO_HUB_UNLOCK`). Here the player is signed in anyway. Not tried against the live server.

## Sign-in on the phone
Email + password works inside the app. Google / Facebook sign-in ends on the web page whose "Return to the app"
link opens the HUB app (`com.viral.gamehub`), not this one: the player has to switch back by hand (the code is on
the clipboard). Fixing it needs a second return link on `docs/auth-callback.html` and that page's address in the
Supabase redirect list: not done.

## Data safety form (answers)
- **Ads: none.** No advertising SDK, no analytics SDK, no advertising ID.
- **Account: required to take a test** (not to open the app). Collected and stored on our server (Supabase):
  email address; nickname (public on the leaderboards); birth month and year (kept to work out the age group;
  only the age group is public; juniors show nickname and scores only); country and, where asked, province
  (public on the leaderboards, not for juniors); language.
- **App activity / game data:** every answer with its time, test results, scores, rankings, achievements, stats.
- **Diagnostics:** "the test stalled / froze" reports (which question, how long) and 🚩 question reports the
  player sends.
- **Purchases:** handled by Google Play; the app keeps only "owned".
- Not shared with third parties. Encrypted in transit. Deletable: in the app (Options > Account > Delete my
  account) and at https://voodoo-nicolas.github.io/voodoo-game-hub/delete-account.html
- Privacy policy: the hub's, https://voodoo-nicolas.github.io/voodoo-game-hub/legal/privacy.html (it must name
  the standalone apps: still open, chat's note).
- Permissions: INTERNET, ACCESS_NETWORK_STATE, VIBRATE, Play BILLING.

## Policy
- Not a clinical test: the listing says "This is a game... not a clinical or professional IQ assessment". Do not
  put it in a Health or Medical category; Game > Trivia / Puzzle / Educational fits.
- Ages: ranked play 13+, under-13 practice only (birth month asked). Target audience in Play Console: 13+ (not
  "designed for children").
- Google review needs a way past the purchase AND a sign-in: one account the server reports as subscribed or
  comped (the comp list is not built), entered in "App access".

## Store assets (`docs/standalone/voodoo_iq/store/`)
- `icon_512.png`: a square cut from the owner's Landing picture (the brain). **Owner OK needed.**
- `feature_1024x500.png`: the owner's hero picture, cropped to the size.
- `screenshots/`: 405x720 PC captures of the real screens (Home, questions, result, leaderboard). Small but
  inside Play's limits (320 px minimum side); sharper ones need a phone capture.
- `listing_en.md`, `listing_es.md`: drafts, the owner approves the text.

## Play Console steps (chat, on the owner's word)
1. Upload `builds/solo/voodoo_iq/iqtest-v1.0.0-b1.aab` to internal testing.
2. Create the in-app product (id as confirmed by the owner), activate it; add licence testers.
3. Store listing, Data safety, App access (the reviewer account), content rating, target audience 13+.
4. Closed test: 12 testers, 14 days.

## Not done / not tested
- No phone run. Real Play Billing never run (PC test billing only). Share sheet untested.
- No real test taken through the standalone build (PC check uses a stand-in for the server); the game itself is
  the audited hub pack v25 plus the standalone section.
- Free tests are counted on the phone, not on the server (see above).
- Product id and price not confirmed by the owner.

## Reviewer unlock (2026-12-23, STANDARDS §21.8)
Options > Account: tap the version line 7 times, a field appears, type the code, OK. The full game opens on that
phone (same effect as the purchase; Play Billing is not changed, licence testers still buy with test cards). The
code is not in the repo (only its SHA-256): the owner has it (`solo-review-codes.txt` beside the keystores) and
types it into Play Console "App access". Tested on PC (`tools/test_solo_review.gd`), not on a phone.
