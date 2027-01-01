extends Node

## Warm start: a 3D world comes onto the screen without the picture standing still on a first start (2026-12-31; the
## idea and what we learned: docs/claude/games-notes.md "First start without a freeze").
## `hub.py sync` copies this file into every game whose scripts name "warm_start.gd"; edit only
## tools/templates/warm_start.gd. Pack-local (not APK): safe on every app version.
##
## On a first start the graphics driver has to build every shader of a world: 30-60 s on the owner's UHD 600. Drawn
## straight away, all of it happens inside one frame and the game looks dead. So after building a world, before it is
## drawn for the first time:
##   const Warm = preload("res://scripts/games/<id>/warm_start.gd")
##   warm = Warm.new(); add_child(warm)
##   warm.card({"title": tr("..."), "color": GOLD, "art": "res://...", "font": font}, node_to_put_it_under)
##   ... build the world ...;  warm.take(root, views)        # root: the Node3D with everything new in it
##   in _process:  if warm.busy: return                      # the game waits; `finished` when it can go on
## PLAY itself starts with `if warm.first(...): return` (see there), and the game makes its shaders through code() / need().
## The views must not be drawn behind a menu that covers them (rest(views, true)), or that is where the stop comes.
## Nothing about the nodes changes: only the rendering server is told to wait.
##   PROBE  the game's plain materials, one of each kind (`plain`), go ahead of the world: loading a model whose material
##          is not compiled stops the picture. Cold or not is known from a marker file, not from a clock.
##   BUILD  (only behind the menu) the steps of ahead(), one a frame.
##   ASK    the things have no shape for the renderer and its materials no shader yet: the engine compiles the shaders on
##          its worker threads, and nothing on the main thread asks for one that is not done.
##   MAKE   (a first start only) they get their shape, unseen, one kind of paint after the other: the driver makes its
##          pipelines, also on worker threads.
##   SHOW   the view is drawn under the card, a few kinds a frame.
## From the second start on it all comes from the shader cache and takes well under a second.
## MAKE works only while the view's MSAA is the project's own (off): use smooth(view). With MSAA 2X the pipelines are
## built in SHOW: a short stop per kind under the card instead of one long one.
##
## ahead(plain, steps, root_of): behind the menu. `plain` = the kinds of StandardMaterial3D the game uses (plain_of). If
## they are not in the cache (a first start) it calls `steps`, one a frame, to build a world nobody sees, and prepares
## that, so PLAY waits less. `steps` returns an Array of Callables; afterwards `root_of` says what they made.
##
## A world that is there from the start, because the Landing shows it (Chess 3D): `if warm.begin(): ...` before anything
## of it is made, then build it with every material a ShaderMaterial whose shader goes through code(), and take() in the
## same frame. No ahead() / first(), and no StandardMaterial3D, Label3D or Sprite3D in it: those bring engine shaders
## that only ahead() sends in front.

## A world that takes long to build itself (Stonewater: seconds of sums) puts the card up before it begins, and says how
## far it is: work(0.0) ... work(1.0), from a loop that gives a frame back every few milliseconds; then take(), or done()
## where nothing has to be prepared. One card, one bar, from PLAY to the first picture.

signal finished

enum {OFF, ASK, MAKE, SHOW, PROBE, BUILD, WORK}
const MEET_MS := 250         # how long the workers wait for each other (_idle)
const GIVE_UP_MS := 120000   # something else keeps a worker busy: go on, at worst the picture stops for a while
const NOTE_S := 3.0

var busy := false            # a world waits to be shown: the game must not run
var step := OFF
var cold := false            # this start, or this world, had shaders to build
var _files := 0              # shaders in the cache on disk before we asked for new ones
var ready_ahead := false     # ahead() got everything done
var _motor: SubViewport
var _root: Node3D
var _more: Array = []
var _views: Array = []
var _rows: Array = []        # things to show together, the same kind of paint: Arrays of nodes
var _at := 0                 # how many of them are through this step
var _by := {}                # the same while it is being collected: kind -> nodes
var _seen := {}
var _worn_by := {}           # every material of the world
var _made := false           # they went through MAKE: they have their shape, but nobody sees them yet
var _asleep := false         # the worker threads are done, the materials get their shaders
var _mats := {}              # the ShaderMaterials of the world
var _before: Array = []      # the same of what take() replaces
var _bare: Array = []        # those without their shader for now
var _fps := -1               # the game's own max_fps while the card slows it down
var _step_at := 0
var _frames := 0
var _last_tick := 0
var _job := -1               # the plain job queued behind the shaders
var _marks: Array = []       # the jobs behind the kinds (_through); -1 = done
var _meet: Array = []        # [task ids, Meeting]
var _asked := false          # the plain materials are on their way
var _worn := -1              # this many of them are through
var _then := Callable()      # what PLAY wanted, while PROBE runs
var _early := false          # begin(): nothing has been drawn yet, the shaders wait until the menu has
var _quick := false          # begin() on a later start: all of it comes out of the cache, so no slowing down for it
var _ahead: Array = []       # [plain, steps, root_of, may]
var _todo: Array = []
var _dot: ColorRect
var _flat: Array = []        # the flat effects still to be drawn once (_find_flat)
var _look: Dictionary = {}
var _under: Node = null
var _kit: Node = null
var _card: Control
var _bar: ProgressBar
var _title: Label
var _note: Label
var _card_t := 0.0
var _from := 0.0             # how far the bar was when the building was over (work)

# ---------- shaders on hold ----------

## The engine stops wherever it needs a shader that is still being compiled: reading a model, drawing any picture after a
## material got it. So while `hold` is on, a new shader stays empty and its code waits here until the world is built. ASK
## hands them all in at once, with their materials taken off them, and puts those back when the workers are done.
## (Compiling a copy first and then the real one out of the cache costs a fifth more, and once the workers got stuck.)
static var hold := false
static var _queue: Array = []        # [Shader, code]
static var _loose: Array = []        # watch()
static var _alive: Array = []        # the materials of the last world that had to be made: thrown away while the driver is
                                     # still at them (20 s after a first start), leaving the race stood still for 21 s
static var _brewing := {}            # Shader -> true: handed in, perhaps not compiled yet
static var _plain: Array = []        # the game's StandardMaterials, one of each kind: while they live, their shaders do
static var _sure := false            # `_plain` is done, this start is known to be a first one or not

## In the game's one place that makes shaders: Warm.code(shader, text) instead of shader.code = text.
static func code(sh: Shader, text: String) -> void:
	if hold:
		sh.code = "shader_type not_yet;"      # not empty: a material never notices when an empty shader gets its code
		_queue.append([sh, text])
	else:
		sh.code = text

## That place hands out a shader it made before: outside a world that is being prepared it is needed now.
static func need(sh: Shader) -> void:
	if hold or _queue.is_empty():
		return
	for i in _queue.size():
		if _queue[i][0] == sh:
			sh.code = _queue[i][1]
			_queue.remove_at(i)
			return

## A material that may end up on nothing in this world: take() finds the others on the shapes that wear them.
static func watch(m: ShaderMaterial) -> ShaderMaterial:
	if hold:
		_loose.append(weakref(m))
	return m

## A copy of a material: duplicate() loses its settings while its shader has no code yet.
static func twin(m: ShaderMaterial) -> ShaderMaterial:
	for q in _queue:
		if q[0] == m.shader:
			var out := ShaderMaterial.new()
			out.shader = m.shader
			var names := RegEx.create_from_string("\\buniform\\s+(?:(?:lowp|mediump|highp)\\s+)?\\w+\\s+(\\w+)")
			for f in names.search_all(q[1]):
				var v = m.get_shader_parameter(f.get_string(1))
				if v != null:
					out.set_shader_parameter(f.get_string(1), v)
			return out
	return m.duplicate()

## What decides the shader of a StandardMaterial3D, as {property: value}: PLAIN lists are made of these.
static func plain_of(m: BaseMaterial3D) -> Dictionary:
	var out := {}
	var base := StandardMaterial3D.new()
	for q in m.get_property_list():
		if q.type in [TYPE_BOOL, TYPE_INT] and q.usage & PROPERTY_USAGE_STORAGE and q.name != "render_priority" and m.get(q.name) != base.get(q.name):
			out[str(q.name)] = m.get(q.name)
	return out

## Written when a world has been shown: this game's shaders are in the cache, for this engine and graphics chip. (A clock
## cannot tell a first start: a fast PC compiles quicker than a busy slow one reads its cache.)
func _note_path() -> String:
	return "user://warm_%s.txt" % get_script().resource_path.get_base_dir().get_file()

func _note_id() -> String:
	return "%s %s %s %s" % [Engine.get_version_info().hash, RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()]

## How many 3D shaders the engine keeps on disk: more than before = this world had new ones.
static func _cached() -> int:
	var n := 0
	for kind in DirAccess.get_directories_at("user://shader_cache") if DirAccess.dir_exists_absolute("user://shader_cache") else []:
		if str(kind).begins_with("Scene"):
			for d in DirAccess.get_directories_at("user://shader_cache/" + kind):
				n += DirAccess.get_files_at("user://shader_cache/%s/%s" % [kind, d]).size()
	return n

# ---------- the view ----------

## Intel's small graphics chips (the owner's PCs).
static func is_weak() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

## Smooth edges for a 3D view: MSAA, but FXAA on weak chips (MAKE needs it, and it costs less there). MSAA loses the
## Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52, 2026-12-13): those go without.
static func smooth(vp: Viewport, most: int = Viewport.MSAA_2X) -> void:
	var gpu := RenderingServer.get_video_adapter_name()
	vp.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in gpu and gpu.to_int() < 700) or is_weak() else most
	if is_weak():
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA

## True until the world may be drawn (a game that steers its view itself asks this).
func hidden() -> bool:
	return busy and step != SHOW

## Something of a world is still being prepared, or waits for its shader: show it with take().
func pending() -> bool:
	return step != OFF or not _queue.is_empty()

## The views rest while a menu covers them whole.
func rest(views: Array, on: bool) -> void:
	if on and _then.is_valid():        # back to the menu before anything had begun
		_then = Callable()
		busy = false
		_slow_down(false)
	if busy:
		return
	for v in views:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_WHEN_VISIBLE

# ---------- a world that is still being built ----------

## See the top. `part` 0..1. Works everywhere, also where no shader can be prepared (take() says so itself).
func work(part: float) -> void:
	if step != WORK:
		if step != OFF:              # what it was preparing behind the menu makes way: as in take(), and what first() said stays
			var held := hold
			_before = _in_the_make()
			_let_go()
			hold = held
		_from = 0.0
		if _card == null or not busy:
			_show_card()
		busy = true
		_go(WORK)
	_from = maxf(_from, clampf(part, 0.0, 1.0) * (0.45 if cold else 0.9))

## Built, and nothing to prepare: the card goes.
func done() -> void:
	if step == WORK:
		_let_go()
		for m in _before:
			_clothe(m)
		_before = []
		finished.emit()

# ---------- a world to be shown ----------

## Whatever it was preparing is not wanted any more (another skin). Behind the menu it begins again when that suits.
func stop() -> void:
	_let_go()
	if not _ahead.is_empty() and not ready_ahead and (cold or not _sure):
		_go(PROBE)

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the menus pause the game

## `look`: title, color, art (path), dark (background), font, top (0..1: where the words begin, 0 = in the middle).
## The card goes right under the node `under` (the menus); `kit` = the HomeKit, if that is another node.
func card(look: Dictionary, under: Node, kit: Node = null) -> void:
	_look = look
	_under = under
	_kit = kit if kit != null else under

## A world that is built at the start (see the top). True = its shaders are on hold from here to take(), which must
## follow in the same frame; false = nothing to do here (no window, web, the compatibility renderer): build as always.
func begin() -> bool:
	if not _can():
		return false
	hold = true
	_quick = FileAccess.file_exists(_note_path()) and FileAccess.get_file_as_string(_note_path()) == _note_id()
	_early = not _quick
	_guard()
	return true

## Closing the app while shaders are being made hangs it (Closing, below): from the first shader on, somebody waits.
func _guard() -> void:
	if OS.has_feature("pc") and not get_tree().root.has_node("WarmClosing"):
		var shut := Closing.new()
		shut.name = "WarmClosing"
		get_tree().root.add_child.call_deferred(shut)

## Shows `root` in `views` without a freeze. Call it when everything is built, in the same frame. `more` = other nodes
## with 3D things of their own (a small SubViewport).
func take(root: Node3D, views: Array, more: Array = []) -> void:
	if not _can():
		done()
		return
	var from := _from if step == WORK else 0.0
	# What it was preparing behind the menu, perhaps half of it, makes way: its materials must not ask for a shader that
	# is still being made either (they share them with the new world; 5 s of standing still).
	var before: Array = _before + _in_the_make()
	_let_go()
	busy = true
	if not _quick:
		_slow_down(true)
	_before = before
	_root = root
	_views = views
	for v in views:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if from <= 0.0:
		_show_card()
	_from = from
	step = ASK
	_step_at = Time.get_ticks_msec()
	_frames = 0
	_more = more
	_out.call_deferred(root)      # deferred: the caller may still be adding to it, but before this frame is drawn

## The materials it is busy with. They stay without their shader for now.
func _in_the_make() -> Array:
	var out: Array = _bare
	_bare = []
	for m in _mats:
		out.append(m)
	if step == BUILD:
		_by.clear()
	return out

## Out of the 3D scene: no pipeline is asked for before its shader is there (that would stop the picture).
func _out(root: Node3D) -> void:
	if not is_instance_valid(root) or root != _root:
		return
	_worn_by.clear()
	_strip([root] + _more)
	_rows = _by.values()
	_seen.clear()
	_by.clear()
	_at = 0
	hold = false
	_files = _cached()
	for q in _queue:
		_brewing[q[0]] = true
	for w in _loose:
		if w.get_ref() != null:
			_mats[w.get_ref()] = true
	_loose.clear()
	for m in _before:                 # still without its shader: that goes back unless it is being made
		if _brewing.has(m.shader):
			_mats[m] = true
		else:
			_clothe(m)
	_before = []
	for m in _mats:
		if _brewing.has(m.shader):
			_bare.append(m)
			RenderingServer.material_set_shader(m.get_rid(), RID())
	_mats.clear()
	if not _early:
		_hand_in()
	_made = false
	_go(ASK)

## The workers get the shaders to compile.
func _hand_in() -> void:
	for q in _queue:
		q[0].code = q[1]
	_queue.clear()

## Takes the shapes from everything under `roots`, sorted by what it is painted with.
func _strip(roots: Array) -> void:
	for r in roots:
		for n in r.find_children("*", "GeometryInstance3D", true, false):
			if _seen.has(n):
				continue
			_seen[n] = true
			var mats := mats_of(n)
			for m in mats:
				if m != null:
					_worn_by[m] = true
				if m is ShaderMaterial and m.shader != null:
					_mats[m] = true
			var key := kind_of(n, mats)
			if not _by.has(key):
				_by[key] = []
			_by[key].append(n)
			RenderingServer.instance_set_base(n.get_instance(), RID())

## The driver's work is handed out while a 3D view is being drawn, any 3D view: a tiny empty one, as the real ones rest.
func _motor_on() -> void:
	if _motor != null:
		return
	_motor = SubViewport.new()
	_motor.size = Vector2i(16, 16)
	_motor.own_world_3d = true
	_motor.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	_motor.add_child(cam)
	add_child(_motor)
	cam.make_current()

static func mats_of(n: GeometryInstance3D) -> Array:
	var mats: Array = []
	if n.material_override != null:
		mats.append(n.material_override)
	elif n is MeshInstance3D and n.mesh != null:
		for i in n.mesh.get_surface_count():
			mats.append(n.get_active_material(i))
	elif n is MultiMeshInstance3D and n.multimesh != null and n.multimesh.mesh != null:
		for i in n.multimesh.mesh.get_surface_count():
			mats.append(n.multimesh.mesh.surface_get_material(i))
	elif (n is GPUParticles3D or n is CPUParticles3D) and n.get("draw_pass_1" if n is GPUParticles3D else "mesh") != null:
		var mesh: Mesh = n.draw_pass_1 if n is GPUParticles3D else n.mesh
		for i in mesh.get_surface_count():
			mats.append(mesh.surface_get_material(i))
	if n.material_overlay != null:
		mats.append(n.material_overlay)
	return mats

## What a thing is painted with, as a key: two things with the same one need the same shader.
static func kind_of(n: GeometryInstance3D, mats: Array) -> String:
	var out := n.get_class()
	for m in mats:
		if m is ShaderMaterial and m.shader != null:
			out += "|%d" % m.shader.get_instance_id()
		elif m is BaseMaterial3D:
			out += "|%s" % [[m.transparency, m.shading_mode, m.cull_mode, m.blend_mode, m.depth_draw_mode, m.no_depth_test, m.billboard_mode,
				m.emission_enabled, m.normal_enabled, m.rim_enabled, m.clearcoat_enabled, m.uv1_triplanar, m.albedo_texture != null, m.vertex_color_use_as_albedo]]
	return out

## These things get their shape back.
func _give(row: Array) -> void:
	for n in row:
		if not is_instance_valid(n):
			continue
		var rid: RID = n.get_instance()
		RenderingServer.instance_set_base(rid, n.get_base())
		if n is MeshInstance3D and n.mesh != null:
			for i in n.get_surface_override_material_count():
				var m: Material = n.get_surface_override_material(i)
				if m != null:
					RenderingServer.instance_set_surface_override_material(rid, i, m.get_rid())

func _clothe(m: ShaderMaterial) -> void:
	if m.shader != null:
		RenderingServer.material_set_shader(m.get_rid(), m.shader.get_rid())

func _hide(row: Array) -> void:
	for n in row:
		if is_instance_valid(n):
			RenderingServer.instance_set_visible(n.get_instance(), false)

func _reveal(row: Array, has_shape: bool) -> void:
	if not has_shape:
		_give(row)
	for n in row:
		if is_instance_valid(n) and n.is_inside_tree():
			RenderingServer.instance_set_visible(n.get_instance(), n.is_visible_in_tree())

## The card needs few pictures a second, and every one costs the shaders time.
func _slow_down(on: bool) -> void:
	if on and _fps < 0:
		_fps = Engine.max_fps
		Engine.max_fps = 24
	elif not on and _fps >= 0:
		Engine.max_fps = _fps
		_fps = -1

func _show() -> void:
	_slow_down(false)
	cold = false                 # the next world of this session is judged by its own new shaders
	_go(SHOW)
	_at = 0
	for v in _views:
		if is_instance_valid(v):
			v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

## The rendering server and the nodes agree again, whatever step this was in.
func _let_go() -> void:
	for row in _by.values():
		if _rows.is_empty():
			_give(row)              # stopped while still collecting
	_seen.clear()
	_by.clear()
	for i in _rows.size():
		if _made or i >= _at:
			_reveal(_rows[i], _made and (step != MAKE or i < _at))
	_rows.clear()
	_at = 0
	_made = false
	_asleep = false
	hold = false
	for m in _bare:
		_clothe(m)
	_bare.clear()
	_mats.clear()
	for v in _views:
		if is_instance_valid(v):
			v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_views = []
	_todo.clear()
	if _motor != null:
		_motor.queue_free()
		_motor = null
	_root = null
	_more = []
	step = OFF
	busy = false
	_slow_down(false)

func _go(to: int) -> void:
	step = to
	if to == PROBE:
		_guard()
	_frames = 0
	_step_at = Time.get_ticks_msec()

# ---------- behind the menu ----------

## See the top. `may` (a Callable, true = now is a good time) keeps it from starting under the hub's cover.
func ahead(plain: Array, steps: Callable, root_of: Callable, may: Callable = Callable()) -> void:
	if not _can():
		return
	_ahead = [plain, steps, root_of, may]
	if _sure:
		return
	_go(PROBE)

static func _can() -> bool:
	return not (DisplayServer.get_name() == "headless" or OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility")

## PLAY was tapped: `if warm.first(start.bind(...)): return` as the first line of whatever begins a game. True = it is not
## known yet whether this is a first start: the card is up and `then` is called in a moment. False = go ahead, and end
## with take(). From here to take() new shaders are on hold.
func first(then: Callable) -> bool:
	if not _can() or _ahead.is_empty():
		return false
	if _sure:
		hold = true
		return false
	if _then.is_valid():
		return true
	_then = then
	busy = true
	_slow_down(true)
	_show_card()
	if step != PROBE:
		_go(PROBE)
	return true

func _tick_ahead(now: int) -> void:
	match step:
		PROBE:
			if not _asked:
				if _then.is_valid():
					pass                         # somebody is waiting
				elif get_tree().root.has_node("ViralLoadingCover") or (_ahead[3].is_valid() and not _ahead[3].call()):
					_frames = 0
					return
				elif _frames == 1:
					_find_flat()
					return
				elif _dot_on() or _frames < 6:   # the menu has been drawn: its own small shaders do not queue behind ours
					return
				if _dot != null:
					_dot.queue_free()
					_dot = null
				_flat.clear()
				_asked = true
				_files = _cached()
				for q in _ahead[0]:
					var m := StandardMaterial3D.new()
					for k in q:
						m.set(k, q[k])
					_plain.append(m)
				RenderingServer.frame_pre_draw.connect(_undress, CONNECT_ONE_SHOT)
				_go(PROBE)
			elif _worn < 0:
				if _idle(now):
					_worn = 0
			elif _worn < _plain.size():
				for k in 3:                      # compiled: a copy of each is drawn with its shader on
					if _worn < _plain.size():
						_plain[_worn] = _plain[_worn].duplicate()
						_worn += 1
				_frames = 0
			elif _frames >= 2 and (_then.is_valid() or not _sure or not _ahead[3].is_valid() or _ahead[3].call()):
				cold = _note_id() != FileAccess.get_file_as_string(_note_path()) if FileAccess.file_exists(_note_path()) else true
				_sure = true
				if _then.is_valid():
					var then := _then
					_then = Callable()
					busy = false
					_slow_down(false)
					_go(OFF)
					if not (_kit != null and _kit.has_method("is_home_visible") and _kit.is_home_visible()):   # gone back meanwhile
						then.call()
				elif cold:
					_todo = _ahead[1].call()
					_go(BUILD)
				else:
					_go(OFF)
		BUILD:
			if not _todo.is_empty():
				hold = true
				(_todo.pop_front() as Callable).call()
				hold = false
				var r = _ahead[2].call()
				if r != null:
					_strip([r])
			if _todo.is_empty():
				_root = _ahead[2].call()
				_out(_root)

## The plain materials let go of their shaders before the picture is drawn: it would wait for every one of them (11 s).
## The shaders go on compiling; the game's own materials of the same kinds find them. Once compiled, a copy of each keeps
## its shader: only a shader that is used is written to the cache on disk.
func _undress() -> void:
	for m in _plain:
		RenderingServer.material_set_shader(m.get_rid(), RID())

## The flat effects of the game (the pause menu's blur, a scope, a vignette), each drawn once as a dot before the world's
## shaders are asked for: whichever is first seen during the wait would stand in the queue behind them all (10 s of standing
## still when Back was pressed during a first load, Amazonia 2026-12-30; 7-12 s after PLAY, Red Mist 2026-12-31).
func _find_flat() -> void:
	_flat.clear()
	if _kit == null or _kit.get_parent() == null:
		return
	var had := {}
	var todo: Array = [_kit.get_parent()]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is CanvasItem and n.material is ShaderMaterial and n.material.shader != null and not had.has(n.material.shader):
			had[n.material.shader] = true
			_flat.append(n.material)
		todo.append_array(n.get_children())

## One a frame. True = there are more.
func _dot_on() -> bool:
	if _flat.is_empty():
		return false
	if _dot == null:
		_dot = ColorRect.new()
		_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dot.size = Vector2(1, 1)
		_dot.z_index = 100
		_kit.get_parent().add_child(_dot)
	_dot.material = _flat.pop_back()
	_frames = 2                          # the last one is drawn too before the queue begins
	return true

# ---------- every frame ----------

func _process(delta: float) -> void:
	if step == OFF:
		_fade_card(delta)
		return
	var now := Time.get_ticks_msec()
	var took := now - _last_tick
	_last_tick = now
	_frames += 1
	if step in [PROBE, BUILD]:
		_tick_ahead(now)
		_tick_card(delta)
		return
	if step == WORK:
		_tick_card(delta)
		return
	if not is_instance_valid(_root) or not _root.is_inside_tree():
		_let_go()                    # the game threw it away
		return
	match step:
		ASK:
			if _early:                    # begin(): the menu is drawn first, or its own small shaders and pipelines
				if get_tree().root.has_node("ViralLoadingCover"):      # queue behind ours (2.4 s of standing still)
					_frames = 0
				elif _frames >= 6:
					_early = false
					_hand_in()
					_go(ASK)
				_tick_card(delta)
				return
			if _asleep:
				for k in _bare.size() if _quick else 6:
					if not _bare.is_empty():
						_clothe(_bare.pop_back())
				if not _bare.is_empty():
					return
				_asleep = false
				_quick = false
				cold = cold or _cached() > _files
				if cold:
					_motor_on()
					_made = true
					_alive = _worn_by.keys()
					_marks.clear()
					_go(MAKE)
				else:
					_show()
			elif _idle(now):
				_asleep = true
				_brewing.clear()
		MAKE:
			if _at < _rows.size():
				if _through() < 2:        # two kinds on their way, so no thread is idle; more would only make the bar jump
					_hide(_rows[_at])
					_give(_rows[_at])
					_at += 1
			elif _through() == 0 and _idle(now):
				if busy:
					_show()
				else:                      # ahead(): there is nobody to show it to yet
					ready_ahead = true
					cold = false
					_let_go()
		SHOW:
			for k in 1 if took > 200 or _frames < 3 else 6:
				if _at >= _rows.size():
					if _frames > 3 and took < 1000:      # the last ones are drawn too
						_let_go()
						var f := FileAccess.open(_note_path(), FileAccess.WRITE)
						if f != null:
							f.store_string(_note_id())
						finished.emit()
						return
					break
				_reveal(_rows[_at], _made)
				_at += 1
	_tick_card(delta)

func _tick_card(delta: float) -> void:
	if _card != null:
		_card_t += delta
		_bar.value = maxf(_bar.value, progress())
		_title.get_parent().visible = _card_t > 0.35
		_note.visible = _card_t > NOTE_S

## 0..1. Nobody can tell how many shaders are left, so the two long waits creep towards their end at this device's pace.
func progress() -> float:
	var t := float(Time.get_ticks_msec() - _step_at)
	var part := _at / maxf(_rows.size(), 1.0)
	var p := 0.0
	match step:
		WORK: return _from
		PROBE: return 0.12 * (1.0 - exp(-t / 5000.0))
		ASK: p = 0.12 + 0.28 * (1.0 - exp(-t / 9000.0))
		MAKE: p = 0.4 + 0.5 * part
		SHOW: p = 0.9 + 0.1 * part
	return _from + (1.0 - _from) * p

# ---------- are the worker threads done? ----------

## Two questions, both needed: a plain job queued behind the shaders has had its turn (so none is left waiting), then as
## many urgent jobs as there are threads all meet (so none is running).
class Meeting extends RefCounted:
	var lock := Mutex.new()
	var here := 0
	var all := 1
	var met := false

	func come() -> void:
		lock.lock()
		here += 1
		met = met or here == all
		lock.unlock()
		var until := Time.get_ticks_msec() + MEET_MS
		while not met and Time.get_ticks_msec() < until:
			OS.delay_msec(4)

## MAKE: a plain job goes into the queue behind every kind. How many of them have not had their turn yet?
func _through() -> int:
	if _marks.size() < _at:             # the kind given a frame ago has been drawn: its pipelines are in the queue now
		_marks.append(WorkerThreadPool.add_task(OS.delay_msec.bind(1)))
	var left := 0
	for i in _marks.size():
		if _marks[i] >= 0:
			if WorkerThreadPool.is_task_completed(_marks[i]):
				WorkerThreadPool.wait_for_task_completion(_marks[i])
				_marks[i] = -1
			else:
				left += 1
	return left

func _idle(now: int) -> bool:
	if OS.has_feature("web") or now - _step_at > GIVE_UP_MS:   # web: one thread, nothing runs behind our back
		return true
	if _frames < 4:
		return false
	if _job < 0:
		_job = WorkerThreadPool.add_task(OS.delay_msec.bind(1))
		return false
	if _meet.is_empty():
		if not WorkerThreadPool.is_task_completed(_job):
			return false
		WorkerThreadPool.wait_for_task_completion(_job)
		var threads := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
		var m := Meeting.new()
		m.all = threads if threads > 0 else maxi(OS.get_processor_count(), 1)
		var ids: Array = []
		for i in m.all:
			ids.append(WorkerThreadPool.add_task(m.come, true))
		_meet = [ids, m]
		return false
	for id in _meet[0]:
		if not WorkerThreadPool.is_task_completed(id):
			return false
	for id in _meet[0]:
		WorkerThreadPool.wait_for_task_completion(id)
	var met: bool = _meet[1].met
	_meet = []
	_job = -1
	return met

## The jobs are script code, so they must be over before the script goes (the app crashed at closing time).
func _exit_tree() -> void:
	hold = false
	_slow_down(false)
	for id in _marks:
		if id >= 0:
			WorkerThreadPool.wait_for_task_completion(id)
	_marks.clear()
	if _meet.is_empty():
		return
	_meet[1].met = true
	for id in _meet[0]:
		WorkerThreadPool.wait_for_task_completion(id)
	_meet = []

# ---------- the card ----------

func _show_card() -> void:
	if _under == null:
		return
	if _card != null:
		_card.queue_free()
	_card_t = 0.0
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = _look.get("dark", Color("0b0d12"))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art_path := str(_look.get("art", ""))
	if art_path != "" and ResourceLoader.exists(art_path):
		var art := TextureRect.new()
		art.texture = load(art_path)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(1, 1, 1, 0.35)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.visible = false
	_card.add_child(box)
	box.anchor_left = 0.12
	box.anchor_right = 0.88
	box.anchor_top = float(_look.get("top", 0.0))
	box.anchor_bottom = 1.0
	var tint: Color = _look.get("color", Color.WHITE)
	_title = Label.new()
	_title.text = str(_look.get("title", ""))
	_title.add_theme_font_size_override("font_size", 32)
	_title.add_theme_color_override("font_color", tint)
	box.add_child(_title)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 14)
	for part in [["background", Color(0, 0, 0, 0.55)], ["fill", tint]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = part[1]
		sb.set_corner_radius_all(7)
		_bar.add_theme_stylebox_override(part[0], sb)
	box.add_child(_bar)
	_note = Label.new()
	_note.text = tr("The first time takes longest. After that it is quick.")
	_note.add_theme_font_size_override("font_size", 22)
	_note.modulate.a = 0.85
	_note.visible = false
	box.add_child(_note)
	for l in [_title, _note]:
		if _look.get("font") is Font:
			l.add_theme_font_override("font", _look.font)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		l.add_theme_constant_override("outline_size", 6)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var host := _under.get_parent()
	host.add_child(_card)
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.move_child(_card, _under.get_index())

func _fade_card(delta: float) -> void:
	if _card == null:
		return
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.modulate.a -= delta * 4.0
	if _card.modulate.a <= 0.0:
		_card.queue_free()
		_card = null

## Closing the app while shaders are being made hangs Godot for good: it frees them while threads still wait for each other
## (4.7.2, also in an empty project). Stands on the root, so it leaves only with the app: the window goes at once, the
## threads get to finish, then the app ends. Phones end the app themselves.
class Closing extends Node:
	const MOST := 120000                  # ms

	func _exit_tree() -> void:
		var from := Time.get_ticks_msec()
		var hid := false
		for i in 3:                       # a job behind the others in both queues; what those jobs asked for: again
			for urgent in [true, false]:
				var id := WorkerThreadPool.add_task(OS.delay_msec.bind(1), urgent)
				while not WorkerThreadPool.is_task_completed(id):
					if Time.get_ticks_msec() - from > MOST:
						return
					if not hid and Time.get_ticks_msec() - from > 150:
						hid = true
						DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
					OS.delay_msec(5)
				WorkerThreadPool.wait_for_task_completion(id)
