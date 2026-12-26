extends Node
## Input actions, and who is driving whom.
##
## Nothing is hard-wired to a character. A "device" is one of:
##   {kind="kb", id=0}   the WASD half of the keyboard
##   {kind="kb", id=1}   the arrow-key half
##   {kind="pad", id=N}  a connected controller
##
## The character-select screen decides which device drives HE and which drives
## SHE, then calls apply(). That's why a single controller can be either of
## them — whoever wants it takes it.

## Human-readable summary, shown on screen by the HUD.
var pad_status: String = "no controllers"

## Current assignment, kept across the scene change into the level.
var he_device := {"kind": "kb", "id": 0}
var she_device := {"kind": "kb", "id": 1}

const PLAYER_ACTIONS := ["left", "right", "down", "jump", "action", "sword",
	"anger", "sadness", "love", "opt_1", "opt_2", "opt_3", "opt_4"]

# Keyboard layouts, indexed by device id.
const KB := [
	{   # 0 — the WASD half
		"left": [KEY_A], "right": [KEY_D], "jump": [KEY_W], "down": [KEY_S],
		"action": [KEY_F], "sword": [KEY_G, KEY_SPACE],
		"anger": [KEY_1], "sadness": [KEY_2], "love": [KEY_3],
		"opt_1": [KEY_1], "opt_2": [KEY_2], "opt_3": [KEY_3], "opt_4": [KEY_4],
	},
	{   # 1 — the arrow-key half
		"left": [KEY_LEFT], "right": [KEY_RIGHT], "jump": [KEY_UP], "down": [KEY_DOWN],
		"action": [KEY_SHIFT], "sword": [KEY_SLASH, KEY_PERIOD],
		"anger": [KEY_8], "sadness": [KEY_9], "love": [KEY_0],
		"opt_1": [KEY_7], "opt_2": [KEY_8], "opt_3": [KEY_9], "opt_4": [KEY_0],
	},
]

const PAD_BUTTONS := {
	"jump": JOY_BUTTON_A, "action": JOY_BUTTON_X, "sword": JOY_BUTTON_Y,
	"anger": JOY_BUTTON_DPAD_LEFT, "sadness": JOY_BUTTON_DPAD_DOWN,
	"love": JOY_BUTTON_DPAD_RIGHT,
	"opt_1": JOY_BUTTON_DPAD_LEFT, "opt_2": JOY_BUTTON_DPAD_DOWN,
	"opt_3": JOY_BUTTON_DPAD_RIGHT, "opt_4": JOY_BUTTON_DPAD_UP,
}


func _ready() -> void:
	for slot in 2:
		for a in PLAYER_ACTIONS:
			_ensure("p%d_%s" % [slot + 1, a])
	_ensure("restart"); _ensure("quit_game"); _ensure("skip_tutorial")

	_bind_keys("quit_game", [KEY_ESCAPE])
	_bind_keys("restart", [KEY_R])
	_bind_keys("skip_tutorial", [KEY_TAB])

	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _refresh_status())
	apply(default_device(0), default_device(1))


## Sensible fallback if the select screen is skipped: pads first, then keyboard.
func default_device(slot: int) -> Dictionary:
	var pads := Input.get_connected_joypads()
	pads.sort()
	if slot < pads.size():
		return {"kind": "pad", "id": pads[slot]}
	return {"kind": "kb", "id": slot}


## Wire a device to a character. slot 0 = HE (p1_*), slot 1 = SHE (p2_*).
func apply(he: Dictionary, she: Dictionary) -> void:
	he_device = he
	she_device = she
	_bind_slot(0, he)
	_bind_slot(1, she)
	# Start and Back stay live on every pad, whoever holds it.
	_clear("skip_tutorial", true); _clear("restart", true)
	for dev in Input.get_connected_joypads():
		_pad_btn("skip_tutorial", dev, JOY_BUTTON_START)
		_pad_btn("restart", dev, JOY_BUTTON_BACK)
	_refresh_status()


## Readable prompt for whatever device is actually driving that character.
## The tutorial must never tell a controller player to press "A and D".
const HINTS := [
	{"left": "A", "right": "D", "jump": "W", "down": "S", "action": "F", "sword": "G",
		"anger": "1", "sadness": "2", "love": "3", "opts": "1-4"},
	{"left": "←", "right": "→", "jump": "↑", "down": "↓", "action": "Right Shift", "sword": "/",
		"anger": "8", "sadness": "9", "love": "0", "opts": "7-0"},
	{"left": "stick ←", "right": "stick →", "jump": "A", "down": "stick ↓", "action": "X", "sword": "Y",
		"anger": "d-pad ←", "sadness": "d-pad ↓", "love": "d-pad →", "opts": "d-pad"},
]


func key_hint(slot: int, what: String) -> String:
	var dev: Dictionary = he_device if slot == 0 else she_device
	var table: Dictionary = HINTS[2] if dev["kind"] == "pad" else HINTS[int(dev["id"])]
	return str(table.get(what, "?"))


func device_label(dev: Dictionary) -> String:
	if dev["kind"] == "kb":
		return "Keyboard (WASD)" if int(dev["id"]) == 0 else "Keyboard (arrows)"
	return "Pad %d — %s" % [int(dev["id"]), Input.get_joy_name(int(dev["id"]))]


func _bind_slot(slot: int, dev: Dictionary) -> void:
	var p := "p%d_" % (slot + 1)
	for a in PLAYER_ACTIONS:
		_clear(p + a, false)

	if dev["kind"] == "kb":
		var layout: Dictionary = KB[int(dev["id"])]
		for a in PLAYER_ACTIONS:
			if layout.has(a):
				_bind_keys(p + a, layout[a])
	else:
		var d := int(dev["id"])
		# Stick moves. The d-pad is feelings ONLY — binding it to both meant
		# pressing left walked you sideways while conjuring anger.
		_pad_axis(p + "left",  d, JOY_AXIS_LEFT_X, -1.0)
		_pad_axis(p + "right", d, JOY_AXIS_LEFT_X,  1.0)
		_pad_axis(p + "down",  d, JOY_AXIS_LEFT_Y,  1.0)   # menus only; never moves a player
		for a in PAD_BUTTONS:
			_pad_btn(p + a, d, PAD_BUTTONS[a])


func _refresh_status() -> void:
	pad_status = "HE = %s   ·   SHE = %s" % [device_label(he_device), device_label(she_device)]
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		pad_status += "      (no controllers detected)"


# ------------------------------------------------------------------ helpers --
func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)   # low deadzone; a high one reads as sluggish


func _clear(action: String, pads_only: bool) -> void:
	if not InputMap.has_action(action):
		return
	for ev in InputMap.action_get_events(action):
		if pads_only and not (ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
			continue
		InputMap.action_erase_event(action, ev)


func _bind_keys(action: String, keys: Array) -> void:
	_ensure(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _pad_btn(action: String, device: int, button: int) -> void:
	_ensure(action)
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _pad_axis(action: String, device: int, axis: int, value: float) -> void:
	_ensure(action)
	var ev := InputEventJoypadMotion.new()
	ev.device = device
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)
