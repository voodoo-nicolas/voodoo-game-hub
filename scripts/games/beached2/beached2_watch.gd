extends Node

## Beached (id beached2): tells a player who is looking at another window that she is done (owner 2027-01-01: "offer
## notifications when the player has completed all actions"). The game itself stands still then (home.pause()), the
## island's clock does not, so this node runs on and compares the two: when the job list runs out, or a build or the
## garden gets ready, the game's button in the taskbar flashes, once each.
## Windows / Linux / macOS only. A phone stops the whole game in the background: a notice there needs Android's own alarm
## and the "notifications" permission in the app itself (docs/claude/beached2.md "Notifications").

var game
var _away := false
var _due: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_away = true
		_due = due_times()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = false
		_due = []

## When there will be something to say, soonest first.
func due_times() -> Array:
	var out: Array = []
	if game == null or game.engine == null or not game.started or game.engine.tut >= 0:
		return out
	for x in [game.engine.busy_until(), game.engine.next_ready()]:
		if x > game.now() + 1.0:
			out.append(x)
	out.sort()
	return out

func _process(_dt: float) -> void:
	if not _away or _due.is_empty() or game.now() < float(_due[0]):
		return
	_due.pop_front()
	if OS.has_feature("pc") and DisplayServer.get_name() != "headless":
		DisplayServer.window_request_attention()
