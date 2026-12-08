class_name InputSetup
extends RefCounted
## Klavye eylemlerini (bir kez) InputMap'e ekler. Hangi sahne önce açılırsa
## açılsın eylemler tanımlı olsun diye her oyun sahnesi `ensure()` çağırır.

const KEYMAP := {
	&"move_left": [KEY_LEFT, KEY_A],
	&"move_right": [KEY_RIGHT, KEY_D],
	&"soft_drop": [KEY_DOWN, KEY_S],
	&"hard_drop": [KEY_SPACE],
	&"rotate_cw": [KEY_UP, KEY_X, KEY_W],
	&"rotate_ccw": [KEY_Z, KEY_Q],
	&"hold": [KEY_C, KEY_SHIFT],
	&"pause": [KEY_ESCAPE, KEY_P],
	&"restart": [KEY_R],
}


static func ensure() -> void:
	for action: StringName in KEYMAP:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in KEYMAP[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
