extends RefCounted

## One entry point for per-game art drawn in code (APK side, used by the Game Browser):
##   logo   = transparent neon icon (game_icons.gd for the first seven games, then the
##            game_logos*.gd sets, one per category batch)
##   teaser = 16:9 mini scene of the game (game_teasers*.gd sets)
## Real art (hub_art.gd: tile_art / hero_art) is separate and wins where a game has it.
## New category batch: add its two files to LOGO_SETS / TEASER_SETS.
## Plan + batches: docs/claude/hub-v2.md "Game art drawn in code".

const GameIcons = preload("res://scripts/common/game_icons.gd")
const GameLogos = preload("res://scripts/common/game_logos.gd")
const GameLogosArcade = preload("res://scripts/common/game_logos_arcade.gd")
const GameLogosPuzzle = preload("res://scripts/common/game_logos_puzzle.gd")
const GameLogosCards = preload("res://scripts/common/game_logos_cards.gd")
const GameLogosRest = preload("res://scripts/common/game_logos_rest.gd")
const GameTeasers = preload("res://scripts/common/game_teasers.gd")
const GameTeasersArcade = preload("res://scripts/common/game_teasers_arcade.gd")
const GameTeasersPuzzle = preload("res://scripts/common/game_teasers_puzzle.gd")
const GameTeasersCards = preload("res://scripts/common/game_teasers_cards.gd")
const GameTeasersRest = preload("res://scripts/common/game_teasers_rest.gd")
const GameLogosBatch6 = preload("res://scripts/common/game_logos_batch6.gd")
const GameTeasersBatch6 = preload("res://scripts/common/game_teasers_batch6.gd")

const LOGO_SETS := [GameLogos, GameLogosArcade, GameLogosPuzzle, GameLogosCards, GameLogosRest, GameLogosBatch6]
const TEASER_SETS := [GameTeasers, GameTeasersArcade, GameTeasersPuzzle, GameTeasersCards, GameTeasersRest, GameTeasersBatch6]

static func has_logo(id: String) -> bool:
	for s in LOGO_SETS:
		if s.has(id):
			return true
	return GameIcons.has(id)

## Draws the logo scaled into Control `c` (call from its `draw` signal).
static func draw_logo(c: Control, id: String) -> void:
	for s in LOGO_SETS:
		if s.has(id):
			s.draw(c, id)
			return
	GameIcons.draw(c, id)

## The logo drawn ONCE into a cached `LOGO_PX` picture (audit 2026-12-15): a logo's circles, arcs and
## polygons are each their own draw call every frame (~60-110 µs apiece, CLAUDE.md), and 24 drawn tiles
## cost ~8x 24 pictures (3.4 vs 0.4 ms GPU on a PC), so Superlite, where every tile is a drawn logo,
## was the heavier menu. Each id gets one SubViewport that renders a few frames, then stops for good;
## its texture stays. Null for an id with no logo.
const LOGO_PX := 200
static var _cache: Node = null

static func logo_texture(id: String) -> Texture2D:
	if not has_logo(id):
		return null
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	if _cache == null or not is_instance_valid(_cache):
		_cache = _LogoCache.new()
		_cache.name = "GameArtCache"
		tree.root.add_child.call_deferred(_cache)   # outlives scene changes: logos stay made
	var vp := _cache.get_node_or_null(id) as SubViewport
	if vp == null:
		vp = SubViewport.new()
		vp.name = id
		vp.size = Vector2i(LOGO_PX, LOGO_PX)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var c := Control.new()
		c.size = Vector2(LOGO_PX, LOGO_PX)
		c.draw.connect(draw_logo.bind(c, id))
		vp.add_child(c)
		_cache.keep(vp)
	return vp.get_texture()

## Holds the logo viewports; switches each one off once it has drawn.
class _LogoCache extends Node:
	var _left := {}   # SubViewport -> frames still to render

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func keep(vp: SubViewport) -> void:
		add_child(vp)
		_left[vp] = 3
		set_process(true)

	func _process(_delta: float) -> void:
		for vp in _left.keys():
			_left[vp] -= 1
			if _left[vp] <= 0:
				vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
				_left.erase(vp)
		set_process(not _left.is_empty())

static func has_teaser(id: String) -> bool:
	for s in TEASER_SETS:
		if s.has(id):
			return true
	return false

static func draw_teaser(c: Control, id: String) -> void:
	for s in TEASER_SETS:
		if s.has(id):
			s.draw(c, id)
			return
