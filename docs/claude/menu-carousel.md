# menu_carousel.gd — shared base for carousel-standard menus

Template: `tools/templates/menu_carousel.gd` (edit only this). `hub.py sync` copies it into every game whose
scripts name `menu_carousel.gd`; it is pack-local, so it works on every app version. Rules: menu-redesign skill.

## Use it

```gdscript
# scripts/games/<id>/<id>_carousel.gd  (kit cfg: "landing": "carousel", "landing_style": preload(this),
#  "records": true, "pause": "carousel", "card_look": Callable(Menu, "card_look"), "pause_look": ..., "thread": _thread)
extends RefCounted
const Base = preload("res://scripts/games/<id>/menu_carousel.gd")

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

class Menu extends Base:
	func accent() -> Color: return Color("e8c15a")
	func thread_art() -> Control: return MyMotif.new()        # small; top of every sub-slide
	func build_screens() -> void:
		var land := add_screen("landing", "landing", my_hero)
		corner(land, "←", kit._on_hub_pressed)
		title(land, kit.tr("MY GAME"))
		var play := go_button("PLAY", _on_play, 140); land.add_child(play)
		var modes := add_screen("modes", "modes")
		corner(modes, "←", kit.back_screen); title(modes, kit.tr("MODES"))
		var row := door_row(modes)
		door(row, kit.tr("CAMPAIGN"), CampaignArt.new(), kit.go_screen.bind("campaign"))
		door(row, kit.tr("TIMED"), TimedArt.new(), _start_timed)
	func layout_extra(s: Vector2) -> void:                    # the Landing's own parts
		...
```

## What the base gives

| Piece | Call | Notes |
|---|---|---|
| Screen root + router | `add_screen(id, type, hero, thread=true)` | registers with the kit; adds a `Thread` slot |
| ← corner | `corner(parent, "←", cb)` | 96 px (≥ 48 dp), role nav, placed top-left |
| Title | `title(parent, text)` | fits its row at every text size, never clipped |
| Buttons | `pill()`, `round_button()`, `icon()` (Landing, max 2), `go_button()` (dominant, named Start; green on setup screens, the game's PLAY look on the landing screen, STANDARDS §9.8a) |
| Doors | `door_row(parent)` + `door(row, word, art, cb, sub)` | one label size per row; `mark(b, on)` = picked |
| Layout | automatic for Corner / Keyword / Thread / Doors / Start; `layout_extra(s)` for the rest |
| Skull badge | automatic: small, top-right, Landing only |
| Kit cards | `card_look(overlay, title, nav, color)`, `pause_look(title, color)` | static; the kit puts card titles on their own row and adds cfg `"thread"` top-right |
| Live numbers | override `on_screen(id)` (call `super(id)`) | the kit calls it when a screen opens |

Poker (`video_poker_carousel.gd`) predates the base and is not built on it.

## Box budget (2026-12-23, STANDARDS §19f)
The base no longer boxes `corner()`, `icon()` and `door()` buttons: `unbox(b, col)` gives them a style that draws
nothing (still a `StyleBoxFlat`, so games that copy it keep working). `mark()` underlines the picked door
(`kit.underline_box`) instead of filling it. Named `unbox` because Archery Master and Archery Clash have their own
`bare()`. Counts after: chess / cannon_duel Landing 3, sudoku 2, their door screens 0.
