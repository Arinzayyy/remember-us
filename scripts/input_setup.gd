extends Node
## Registers all input actions at runtime.
##
## Doing this in code (rather than in project.godot) keeps the input map
## readable and easy to edit — change a keycode here and it just works.
##
## PLAYER 1 (he)  — left side of keyboard, or gamepad 0
## PLAYER 2 (she) — right side of keyboard, or gamepad 1

func _ready() -> void:
	# ---- PLAYER 1: WASD, F, emotions on 1/2/3 ----
	_action("p1_left",    [KEY_A])
	_action("p1_right",   [KEY_D])
	_action("p1_jump",    [KEY_W])
	_action("p1_action",  [KEY_F])
	_action("p1_anger",   [KEY_1])
	_action("p1_sadness", [KEY_2])
	_action("p1_love",    [KEY_3])

	# ---- PLAYER 2: arrows, right shift, emotions on 8/9/0 ----
	_action("p2_left",    [KEY_LEFT])
	_action("p2_right",   [KEY_RIGHT])
	_action("p2_jump",    [KEY_UP])
	_action("p2_action",  [KEY_SHIFT])   # right shift
	_action("p2_anger",   [KEY_8])
	_action("p2_sadness", [KEY_9])
	_action("p2_love",    [KEY_0])

	# ---- GAMEPADS: device 0 = P1, device 1 = P2 ----
	# Emotions live on the D-pad so the face buttons stay free for actions.
	for i in 2:
		var p := "p%d_" % (i + 1)
		_pad_axis(p + "left",  i, JOY_AXIS_LEFT_X, -1.0)
		_pad_axis(p + "right", i, JOY_AXIS_LEFT_X,  1.0)
		_pad_btn(p + "jump",    i, JOY_BUTTON_A)
		_pad_btn(p + "action",  i, JOY_BUTTON_X)
		_pad_btn(p + "anger",   i, JOY_BUTTON_DPAD_LEFT)
		_pad_btn(p + "sadness", i, JOY_BUTTON_DPAD_DOWN)
		_pad_btn(p + "love",    i, JOY_BUTTON_DPAD_RIGHT)

	# ---- MEMORY-GATE ANSWERS ----
	# Direct-to-option keys, deliberately: a moving cursor would show your
	# partner what you're hovering, and the whole point is that they can't see.
	# These reuse the emotion keys — emotions aren't used during a gate.
	_action("p1_opt_1", [KEY_1]); _action("p1_opt_2", [KEY_2])
	_action("p1_opt_3", [KEY_3]); _action("p1_opt_4", [KEY_4])
	_action("p2_opt_1", [KEY_7]); _action("p2_opt_2", [KEY_8])
	_action("p2_opt_3", [KEY_9]); _action("p2_opt_4", [KEY_0])
	for i in 2:
		var p := "p%d_opt_" % (i + 1)
		_pad_btn(p + "1", i, JOY_BUTTON_DPAD_LEFT)
		_pad_btn(p + "2", i, JOY_BUTTON_DPAD_DOWN)
		_pad_btn(p + "3", i, JOY_BUTTON_DPAD_RIGHT)
		_pad_btn(p + "4", i, JOY_BUTTON_DPAD_UP)

	# ---- SHARED ----
	_action("restart", [KEY_R])
	_action("quit_game", [KEY_ESCAPE])
	_action("skip_tutorial", [KEY_TAB])
	for i in 2:
		_pad_btn("skip_tutorial", i, JOY_BUTTON_START)


func _action(name: String, keys: Array) -> void:
	if not InputMap.has_action(name):
		InputMap.add_action(name, 0.5)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(name, ev)


func _pad_btn(name: String, device: int, button: int) -> void:
	if not InputMap.has_action(name):
		InputMap.add_action(name, 0.5)
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button
	InputMap.action_add_event(name, ev)


func _pad_axis(name: String, device: int, axis: int, value: float) -> void:
	if not InputMap.has_action(name):
		InputMap.add_action(name, 0.5)
	var ev := InputEventJoypadMotion.new()
	ev.device = device
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(name, ev)
