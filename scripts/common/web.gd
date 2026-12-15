extends RefCounted

## The browser build (Safari on iPhone, any desktop browser) -- see CLAUDE.md
## "Web version". It bundles every game, so nothing is downloaded, and it
## runs on one thread. Everything here is only used when OS.has_feature("web").

## Cut down to the characters the app uses by `hub.py web` (rerun it when
## new emoji or symbols appear in the code). Only the Web preset exports them.
const FONTS := [
	"res://assets/web_fonts/emoji.ttf",    # Noto Color Emoji (the one Android uses)
	"res://assets/web_fonts/symbols.ttf",  # DejaVu Sans: arrows, shapes, math
]

static func active() -> bool:
	return OS.has_feature("web")

## A browser page can't reach the phone's own fonts, so every emoji and
## symbol would be an empty box: hang the bundled fonts behind the default
## font. Runs from an autoload, before the first screen shapes any text.
static func install_fonts() -> void:
	var extra: Array[Font] = []
	for path in FONTS:
		if ResourceLoader.exists(path):
			extra.append(load(path))
	if extra.is_empty():
		return
	var done := {}
	for font: Font in [ThemeDB.fallback_font, ThemeDB.get_default_theme().default_font]:
		if font == null or done.has(font):
			continue
		done[font] = true
		var list: Array[Font] = font.fallbacks.duplicate()
		list.append_array(extra)
		font.fallbacks = list

## 2026-12-15: GitHub refuses files over 100 MB, so the page is the hub
## (index.pck) plus the games in games-1.pck, games-2.pck... (`hub.py web`). The
## page downloads them all before the engine starts and puts them here; Catalog
## mounts them before it looks for the bundled games. Returns how many.
const GAME_PACK := "/games-%d.pck"

static func mount_game_packs() -> int:
	var n := 0
	while FileAccess.file_exists(GAME_PACK % (n + 1)):
		n += 1
		if not ProjectSettings.load_resource_pack(GAME_PACK % n, false):
			push_error("Web: couldn't mount " + GAME_PACK % n)
	return n

## The web build's "update": GitHub Pages always serves the newest build.
static func reload() -> void:
	JavaScriptBridge.eval("location.reload()")
