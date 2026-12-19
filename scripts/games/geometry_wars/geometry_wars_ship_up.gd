extends RefCounted

## Ship upgrades (owner 2026-12-19: "once all familiars are unlocked, you should be able to
## upgrade your ship: higher speed, firing rate, magnetism for the souls, being able to drop
## sentry towers, or flares/distractions"). They open once every familiar has come
## (Campaign.ship_open) and work in the campaign and Cursed only (the classic modes keep
## their leaderboards fair). Paid like a familiar's upgrades: every campaign score, won or
## lost, also fills the ship's own pool once it is open (Campaign.add_points).
##
##   speed   top speed +6% a level
##   fire    shots come 7% sooner a level
##   magnet  souls are drawn in from 30% farther a level
##   sentry  a tower drops where you are every SENTRY_EVERY s; it zaps the nearest enemy
##           in reach for SENTRY_LIFE s, then fades (no button: touch screens have no room)
##   flare   when an enemy gets close, a flare pops out behind you and every chaser goes
##           for it for FLARE_LIFE s; then it waits FLARE_EVERY s (no button either)
## A stat at level 0 does nothing (sentry and flare only start at level 1).

const STATS := ["speed", "fire", "magnet", "sentry", "flare"]
const LABELS := {"speed": "💨 Speed", "fire": "🔥 Fire rate", "magnet": "🧲 Soul magnet",
	"sentry": "🗼 Sentry towers", "flare": "✨ Flares"}
const DESCS := {
	"speed": "Your skull flies faster.",
	"fire": "Your pins fire more often.",
	"magnet": "Souls fly to you from farther away.",
	"sentry": "Drops towers that shoot enemies.",
	"flare": "A flare draws close enemies away.",
}
const MAX_LEVEL := 5
## Same price list as a familiar's (Drones.UPGRADE_COST): it should take a while.
const COST := [500000, 1500000, 3000000, 6000000, 10000000]

const SENTRY_EVERY := [0.0, 22.0, 19.0, 16.0, 13.0, 10.0]
const SENTRY_LIFE := [0.0, 8.0, 9.0, 10.0, 11.0, 12.0]
const SENTRY_RANGE := 9.0      # squares
const SENTRY_FIRE := 0.32      # seconds between shots
const FLARE_EVERY := [0.0, 20.0, 17.0, 14.0, 11.0, 8.0]
const FLARE_LIFE := 2.6
const FLARE_TRIGGER := 2.6     # squares: an enemy this close sets one off
const COLOR := Color(1.0, 0.82, 0.35)

static func lv(up: Dictionary, stat: String) -> int:
	return clampi(int(up.get(stat, 0)), 0, MAX_LEVEL)

static func speed_k(up: Dictionary) -> float:
	return 1.0 + 0.06 * lv(up, "speed")

static func fire_k(up: Dictionary) -> float:
	return 1.0 - 0.07 * lv(up, "fire")

static func magnet_k(up: Dictionary) -> float:
	return 1.0 + 0.3 * lv(up, "magnet")
