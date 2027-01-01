extends RefCounted

## Every external address and tunable the app depends on, in one place.
## Moving hosting (a new repo, a new release tag for packs, a new Supabase
## project) should only ever mean editing this file.
##
## tools/hub.py reads the GITHUB_* and PACK_RELEASE_TAG constants below with a
## simple regex, so keep them as plain `const NAME := "value"` lines.

const GITHUB_OWNER := "voodoo-nicolas"
const GITHUB_REPO := "voodoo-game-hub"
const GITHUB_BRANCH := "master"
## GitHub release that hosts every game's .pck.
const PACK_RELEASE_TAG := "packs-v1"

## The Terms/EULA and Privacy Policy as web pages (GitHub Pages, docs/legal/): the consent
## screen links to them instead of making the player scroll through the text.
# const TERMS_URL := "https://" + GITHUB_OWNER + ".github.io/" + GITHUB_REPO + "/legal/terms.html"
const TERMS_URL := "https://viralgamehub.github.io/terms.html"
const PRIVACY_URL := "https://" + GITHUB_OWNER + ".github.io/" + GITHUB_REPO + "/legal/privacy.html"
const REPO_URL := "https://github.com/" + GITHUB_OWNER + "/" + GITHUB_REPO
const RELEASES_PAGE_URL := REPO_URL + "/releases/latest"
const LATEST_RELEASE_API := "https://api.github.com/repos/" + GITHUB_OWNER + "/" + GITHUB_REPO + "/releases/latest"
const MANIFEST_URL := "https://raw.githubusercontent.com/" + GITHUB_OWNER + "/" + GITHUB_REPO + "/" + GITHUB_BRANCH + "/manifest.json"
## hub_layout.json beside it: banner, Home rows, category changes (scripts/common/hub_layout.gd).
const LAYOUT_URL := "https://raw.githubusercontent.com/" + GITHUB_OWNER + "/" + GITHUB_REPO + "/" + GITHUB_BRANCH + "/hub_layout.json"
## Fallback when a manifest entry has no "url" of its own.
const PACK_BASE_URL := REPO_URL + "/releases/download/" + PACK_RELEASE_TAG + "/"
## The shared music library (since v0.33, music_library.gd): the track list
## the owner's Viral Music Drop tool (tools/music_drop/) commits, and the
## GitHub pre-release its OGG files are uploaded to.
const MUSIC_RELEASE_TAG := "music-v1"
const MUSIC_LIST_URL := "https://raw.githubusercontent.com/" + GITHUB_OWNER + "/" + GITHUB_REPO + "/" + GITHUB_BRANCH + "/media/music/music.json"
## Join links (STANDARDS §5, since v0.31): the lobby shares
## JOIN_PAGE_URL + "?g=<game id>&c=<CODE>" (docs/j/index.html on GitHub
## Pages) as text and as a QR code. No domain yet, so no App Link: the page
## shows the code and how to join.
## The crisis help numbers published on GitHub Pages (docs/crisis_resources.json), so they
## can change without an app release. See scripts/common/crisis_help.gd.
const CRISIS_URL := "https://" + GITHUB_OWNER + ".github.io/" + GITHUB_REPO + "/crisis_resources.json"
const JOIN_PAGE_URL := "https://" + GITHUB_OWNER + ".github.io/" + GITHUB_REPO + "/j/"

## Static pages on GitHub Pages that Supabase Auth redirects to (docs/). Both URLs must be
## in the Supabase dashboard > Authentication > URL Configuration > Redirect URLs, or
## Supabase falls back to the Site URL and the link lands on the wrong page.
const RESET_PAGE_URL := "https://" + GITHUB_OWNER + ".github.io/" + GITHUB_REPO + "/reset-password.html"
const AUTH_CALLBACK_URL := "https://" + GITHUB_OWNER + ".github.io/" + GITHUB_REPO + "/auth-callback.html"

## Publishable/anon key only -- safe to ship, it grants nothing beyond what the
## project's Row Level Security allows. Never put the service_role key here.
const SUPABASE_URL := "https://swyzfsyvmqxabhvvhhtn.supabase.co"
const SUPABASE_ANON_KEY := "sb_publishable_uyB6Ssw-KTcOAAB-QJCRDQ_sTNfPuhT"

## Seconds before a small JSON request (manifest, update check, auth) gives up.
## Without a timeout, HTTPRequest waits forever on a dead connection.
const HTTP_TIMEOUT := 10.0
## Seconds a download may go without the transfer finishing. Generous on
## purpose: slow mobile data is fine, a connection that died is not.
const DOWNLOAD_TIMEOUT := 180.0
## How long a fetched manifest is trusted before a tile tap refetches it.
const MANIFEST_MAX_AGE_SEC := 300

## Play Billing products -- the ONE place for their ids (docs/BILLING.md lists
## them for Play Console; supabase/functions/_shared/store.ts and tools/hub.py
## `products` must match, `hub.py check` compares them). Since 2026-11-19 all
## are monthly auto-renewing subscriptions with base plan STORE_BASE_PLAN:
## the hub ($4.99; offer: 15-day free trial + $2.99 for 3 months; owner 2026-12-15, the trial was 7 days) and one per
## paid game ($1; the 3-day game trial is ours, server-side, no card).
const STORE_HUB_PRODUCT := "hub_monthly"
const STORE_GAME_PRODUCT := "game_%s_monthly"
const STORE_BASE_PLAN := "monthly"
## One-time items (owner 2026-12-31): a chess set for Chess 3D, `chess_set_<set id>`, bought once and kept.
## NOT part of the hub subscription. docs/BILLING.md "One-time items"; the server's copy is _shared/store.ts.
const STORE_ITEM_PREFIXES := ["chess_set_"]
## The Play Store package (the sideloaded APK is com.viral.voodoo).
const PLAY_PACKAGE := "com.viral.gamehub"
const PLAY_SUBSCRIPTIONS_URL := "https://play.google.com/store/account/subscriptions"
const HUB_PLAY_URL := "https://play.google.com/store/apps/details?id=" + PLAY_PACKAGE
const DELETE_ACCOUNT_URL := "https://" + GITHUB_OWNER + ".github.io/" + GITHUB_REPO + "/delete-account.html"

## Standalone apps (docs/STANDALONE_PLAN.md, scripts/common/solo.gd): games that ALSO ship as
## their own Google Play app. One entry per app; `tools/hub.py` STANDALONE carries a copy
## (`hub.py check` compares them) and writes the export preset from it.
##   package      the Play applicationId (permanent once uploaded)
##   product      the ONE in-app product, bought once (not a subscription); its price lives
##                in Play Console only, the app shows what Play reports
##   free_levels  levels that play with no account and no purchase
## "review": SHA-256 of "<package>:<code>" for the hidden reviewer unlock (solo.gd review_unlock):
## Google's reviewers cannot buy, so Play Console's "App access" gives them the code. The code
## itself is NEVER written in this repo (it is public): tools/solo_review.py makes a new one.
## "version" / "build" = hub.py STANDALONE version_name / version_code (lint).
const SOLO := {
	"ink_ninja": {"package": "com.viral.inkninja", "title": "Ink Ninja", "scene": "res://scenes/games/ink_ninja/ink_ninja.tscn", "product": "inkninja_unlock", "free_levels": 4, "version": "1.1.0", "build": 3, "review": "6d05a97b82f7cd2fd5f9395631574fde92b80e533e7180b3aa8206bab5a87de5"},
	# IQ Test: free_levels 1 = ONE free scored test (the game counts it itself: voodoo_iq_tier.gd).
	"voodoo_iq": {"package": "com.viral.iqtest", "title": "IQ Test", "scene": "res://scenes/games/voodoo_iq/voodoo_iq.tscn", "product": "iqtest_unlock", "free_levels": 1, "version": "1.0.0", "build": 2, "review": "4a96727aa7e14d888b03f4bc773bdaf6ebb32a4b64a5a0db52ee6110074f4442"},
}
## Hub subscribers play every standalone free while subscribed (owner 2026-12-14): the app
## asks the hub's store_status for the signed-in account. false = ship without it.
const SOLO_HUB_UNLOCK := true
