extends Node
## "Who are you?" — the character-select screen.
##
## The point of this screen is that a single controller shouldn't decide who
## you play. Whoever wants the pad takes it, and the other person takes a half
## of the keyboard.
##
## Every device claims a side using ITS OWN left/right, and locks in with ITS
## OWN action button. Nobody has to learn a special menu control.

const HE := 0
const SHE := 1

var devices: Array = []       # {dev, label, hover, locked, prev_l, prev_r, prev_ok}
var starting := false

var panel_he: ColorRect
var panel_she: ColorRect
var lbl_title: Label
var lbl_hint: Label
var lbl_he: Label
var lbl_she: Label
var lbl_tokens: Array = []


func _ready() -> void:
	_gather_devices()
	_build_ui()


func _gather_devices() -> void:
	devices.clear()
	for id in 2:
		devices.append(_mk({"kind": "kb", "id": id}))
	var pads := Input.get_connected_joypads()
	pads.sort()
	for d in pads:
		devices.append(_mk({"kind": "pad", "id": d}))


func _mk(dev: Dictionary) -> Dictionary:
	return {
		"dev": dev, "label": InputSetup.device_label(dev),
		"hover": -1, "locked": false,
		"prev_l": false, "prev_r": false, "prev_ok": false,
	}


# ====================================================================== UI ==
func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.11, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	panel_he = ColorRect.new()
	panel_he.color = Color(0.29, 0.47, 0.75, 0.28)
	panel_he.position = Vector2(120, 170)
	panel_he.size = Vector2(460, 330)
	add_child(panel_he)

	panel_she = ColorRect.new()
	panel_she.color = Color(0.75, 0.40, 0.52, 0.28)
	panel_she.position = Vector2(700, 170)
	panel_she.size = Vector2(460, 330)
	add_child(panel_she)

	lbl_title = _mklabel(52, Vector2(140, 70), Vector2(1000, 70))
	lbl_title.text = "WHO ARE YOU?"
	add_child(lbl_title)

	lbl_he = _mklabel(40, Vector2(120, 200), Vector2(460, 60))
	lbl_he.text = "HE"
	lbl_he.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
	add_child(lbl_he)

	lbl_she = _mklabel(40, Vector2(700, 200), Vector2(460, 60))
	lbl_she.text = "SHE"
	lbl_she.add_theme_color_override("font_color", Color(1.0, 0.65, 0.78))
	add_child(lbl_she)

	var sub_he := _mklabel(19, Vector2(120, 250), Vector2(460, 60))
	sub_he.text = "carries her · sword · plants a step"
	sub_he.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	add_child(sub_he)

	var sub_she := _mklabel(19, Vector2(700, 250), Vector2(460, 60))
	sub_she.text = "jumps higher · bow · builds the way across"
	sub_she.add_theme_color_override("font_color", Color(0.85, 0.72, 0.78))
	add_child(sub_she)

	for i in devices.size():
		var l := _mklabel(21, Vector2(0, 0), Vector2(440, 34))
		add_child(l)
		lbl_tokens.append(l)

	lbl_hint = _mklabel(21, Vector2(140, 590), Vector2(1000, 90))
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(lbl_hint)
	_refresh()


func _mklabel(size: int, pos: Vector2, dim: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = dim
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


# =================================================================== INPUT ==
func _process(_delta: float) -> void:
	if starting:
		return
	for d in devices:
		var l := _read(d, "left")
		var r := _read(d, "right")
		var ok := _read(d, "ok")

		if l and not d["prev_l"]:
			_move(d, HE)
		if r and not d["prev_r"]:
			_move(d, SHE)
		if ok and not d["prev_ok"]:
			if d["locked"]:
				d["locked"] = false
			elif d["hover"] != -1 and not _taken(d["hover"], d):
				d["locked"] = true

		d["prev_l"] = l
		d["prev_r"] = r
		d["prev_ok"] = ok

	_refresh()

	if _claimed(HE) != null and _claimed(SHE) != null:
		starting = true
		InputSetup.apply(_claimed(HE)["dev"], _claimed(SHE)["dev"])
		lbl_hint.text = "Starting…"
		await get_tree().create_timer(0.45).timeout
		get_tree().change_scene_to_file("res://scenes/questions.tscn")


## Read a device's own controls directly — the input map isn't assigned yet.
func _read(d: Dictionary, what: String) -> bool:
	var dev: Dictionary = d["dev"]
	if dev["kind"] == "kb":
		if int(dev["id"]) == 0:
			match what:
				"left":  return Input.is_physical_key_pressed(KEY_A)
				"right": return Input.is_physical_key_pressed(KEY_D)
				"ok":    return Input.is_physical_key_pressed(KEY_F)
		else:
			match what:
				"left":  return Input.is_physical_key_pressed(KEY_LEFT)
				"right": return Input.is_physical_key_pressed(KEY_RIGHT)
				"ok":    return Input.is_physical_key_pressed(KEY_SHIFT)
		return false

	var id := int(dev["id"])
	match what:
		"left":
			return Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT) \
				or Input.get_joy_axis(id, JOY_AXIS_LEFT_X) < -0.5
		"right":
			return Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_RIGHT) \
				or Input.get_joy_axis(id, JOY_AXIS_LEFT_X) > 0.5
		"ok":
			return Input.is_joy_button_pressed(id, JOY_BUTTON_A)
	return false


func _move(d: Dictionary, side: int) -> void:
	if d["locked"]:
		return
	if _taken(side, d):
		return
	d["hover"] = side


## Is this character already locked by somebody else?
func _taken(side: int, me: Dictionary) -> bool:
	for d in devices:
		if d != me and d["locked"] and d["hover"] == side:
			return true
	return false


func _claimed(side: int):
	for d in devices:
		if d["locked"] and d["hover"] == side:
			return d
	return null


func _refresh() -> void:
	var rows := {HE: 0, SHE: 0}
	for i in devices.size():
		var d: Dictionary = devices[i]
		var l: Label = lbl_tokens[i]
		if d["hover"] == -1:
			l.visible = false
			continue
		l.visible = true
		var side: int = d["hover"]
		var col: float = 130.0 if side == HE else 710.0
		l.position = Vector2(col, 310.0 + rows[side] * 36.0)
		rows[side] += 1
		l.text = ("✔  " if d["locked"] else "•  ") + str(d["label"])
		l.add_theme_color_override("font_color",
			Color(1, 1, 1) if d["locked"] else Color(0.72, 0.74, 0.80))

	var unclaimed := PackedStringArray()
	for d in devices:
		if not d["locked"]:
			unclaimed.append(str(d["label"]))

	if _claimed(HE) == null or _claimed(SHE) == null:
		lbl_hint.text = "Use your own LEFT / RIGHT to pick a side, then your ACTION button to lock in.\n" \
			+ "Keyboard: A / D then F      ·      arrows then Right Shift      ·      Pad: stick or d-pad then A\n" \
			+ "Waiting for both characters to be claimed."
	else:
		lbl_hint.text = "Locked in."
