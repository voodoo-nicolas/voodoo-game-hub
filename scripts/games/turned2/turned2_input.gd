extends RefCounted

## Registers the keyboard actions in code (not in project.godot) because a pack runs with
## the hub's project.godot. Safe to call many times. Layout from Turned's CLAUDE.md §3:
## arrows/WASD walk, Shift runs, E = A, C or Ctrl = B (sneak), Esc = Pause, Tab = Menu,
## Q and R turn the view (as the mouse does), I = the inventory, M = the map (on a gamepad Y; on a phone a tap on the compass). X is registered but does nothing yet.

const ACTIONS := {
	"tn_left": [KEY_A, KEY_LEFT],
	"tn_right": [KEY_D, KEY_RIGHT],
	"tn_up": [KEY_W, KEY_UP],
	"tn_down": [KEY_S, KEY_DOWN],
	"tn_a": [KEY_E, KEY_ENTER],
	"tn_b": [KEY_C, KEY_CTRL],
	"tn_run": [KEY_SHIFT],
	"tn_x": [KEY_SPACE, KEY_J],
	"tn_y": [KEY_K],
	"tn_pause": [KEY_ESCAPE],
	"tn_menu": [KEY_TAB],
	"tn_map": [KEY_M],
	"tn_items": [KEY_I],             # the inventory
	"tn_turn_l": [KEY_Q],            # the view, without a mouse
	"tn_turn_r": [KEY_R],
	"tn_debug_hurt": [KEY_F10],
	"tn_debug_time": [KEY_F9],
	"tn_debug_dialogue": [KEY_F8],
	"tn_debug_next": [KEY_F7],
	"tn_debug_jump": [KEY_F6],
}

static func ensure_actions() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
			for key in ACTIONS[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = key
				InputMap.action_add_event(action, ev)

static func release_all() -> void:
	for action in ACTIONS:
		Input.action_release(action)
