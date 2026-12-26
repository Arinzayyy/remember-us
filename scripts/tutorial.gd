class_name Tutorial
extends Node
## A tutorial written for someone who has never held a controller.
##
## Rules it follows, deliberately:
##   1. ONE thing at a time. Never show two instructions at once.
##   2. Learn by doing — nothing is a wall of text you dismiss.
##   3. Each player sees their OWN progress tick, so the newer player can see
##      she did it right, instead of waiting to be told.
##   4. Nothing here can be failed. There is no way to get it wrong.
##   5. It teaches getting it WRONG on purpose, so the first real mistake
##      later is familiar instead of alarming.

signal finished

var game: Node3D
var step: int = 0
var active := true

# per-step progress
var did := {"p1": false, "p2": false, "event": false}

var panel: ColorRect
var lbl_step: Label
var lbl_keys: Label
var lbl_ticks: Label

const HE := "[HE]"
const SHE := "[SHE]"

# Each step: what to say, the keys, and how it is satisfied.
#   mode: "both"  — both players must do their own thing
#         "event" — the game reports something happened
#         "near"  — they simply have to stand close together
var STEPS := [
	{
		"say": "Yall dont remember NOTHING, but they look cute right???\nStart by walking.",
		"keys": "HE:  {he:left}  and  {he:right}           SHE:  {she:left}  and  {she:right}",
		"mode": "both",
	},
	{
		"say": "Now some tutorial rubbish, both of yall jump,\nshe jumps higher because its a cool mechanic",
		"keys": "HE:  {he:jump}           SHE:  {she:jump}",
		"mode": "both",
	},
	{
		"say": "You can't do anything important apart.\nStand next to each other.",
		"keys": "walk together",
		"mode": "near",
	},
	{
		"say": "Now get in your feelings together. Both of you hold ANGER.\nNeither of you can see what the other picked — so SAY IT OUT LOUD.",
		"keys": "HE:  hold {he:anger}           SHE:  hold {she:anger}",
		"mode": "event",
	},
	{
		"say": "Now get it wrong on purpose.\nOne of you hold ANGER, the other hold SADNESS.",
		"keys": "HE:  hold {he:anger} or {he:sadness}           SHE:  hold {she:anger} or {she:sadness}",
		"mode": "event",
	},
	{
		"say": "He can pick her up because he super strong.\nHE: stand right next to her and press {he:action}.",
		"keys": "HE:  {he:action}",
		"mode": "event",
	},
	{
		"say": "Now aim. HOLD {he:action} and a line of dots shows exactly where she'll go.\nLet go of {he:action} to throw her along it.",
		"keys": "HE:  hold {he:action}, then release",
		"mode": "event",
	},
	{
		"say": "One more. Right after he throws you, you get a second jump in mid-air.\nSHE: get thrown again, and press {she:jump} while you're flying.",
		"keys": "HE:  throw her           SHE:  {she:jump}  in the air",
		"mode": "event",
	},
	{
		"say": "Last thing — your bow. Shoot a TOTEM and HOLD it.\nThe platform stays out while you hold. You can't walk on it. He can.",
		"keys": "SHE:  {she:action}",
		"mode": "event",
	},
]


func setup(g: Node3D, hud: CanvasLayer) -> void:
	game = g
	active = false          # dormant until the opening scene finishes
	_build_ui(hud)
	_hide_ui()


## The opening dialogue is over. Now teach them.
func begin() -> void:
	active = true
	panel.visible = true
	lbl_step.visible = true
	lbl_keys.visible = true
	lbl_ticks.visible = true
	_refresh()


func _hide_ui() -> void:
	panel.visible = false
	lbl_step.visible = false
	lbl_keys.visible = false
	lbl_ticks.visible = false


func _build_ui(hud: CanvasLayer) -> void:
	panel = ColorRect.new()
	panel.color = Color(0.06, 0.07, 0.12, 0.88)
	panel.position = Vector2(140, 96)
	panel.size = Vector2(1000, 140)
	hud.add_child(panel)

	lbl_step = _mk(hud, 28, Vector2(160, 104), Vector2(960, 76))
	lbl_keys = _mk(hud, 24, Vector2(160, 178), Vector2(960, 32))
	lbl_keys.add_theme_color_override("font_color", Color(0.99, 0.85, 0.45))
	lbl_ticks = _mk(hud, 21, Vector2(160, 206), Vector2(960, 28))


func _mk(hud: CanvasLayer, size: int, pos: Vector2, dim: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = pos
	l.size = dim
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(l)
	return l


func _process(_delta: float) -> void:
	if not active:
		return

	if Input.is_action_just_pressed("skip_tutorial"):
		_finish()
		return

	var s: Dictionary = STEPS[step]
	match str(s["mode"]):
		"both":
			if step == 0:
				if Input.is_action_pressed("p1_left") or Input.is_action_pressed("p1_right"):
					did["p1"] = true
				if Input.is_action_pressed("p2_left") or Input.is_action_pressed("p2_right"):
					did["p2"] = true
			else:
				if Input.is_action_just_pressed("p1_jump"):
					did["p1"] = true
				if Input.is_action_just_pressed("p2_jump"):
					did["p2"] = true
			if did["p1"] and did["p2"]:
				_advance()
		"near":
			if game.p1.global_position.distance_to(game.p2.global_position) <= game.CONJURE_RANGE:
				_advance()
		"event":
			if did["event"]:
				_advance()

	_refresh()


## The game tells us when something noteworthy happened.
func notify(what: String) -> void:
	if not active:
		return
	var expected := ""
	match step:
		3: expected = "conjure_match"
		4: expected = "conjure_mismatch"
		5: expected = "carry"
		6: expected = "launch"
		7: expected = "air_jump"
		8: expected = "bow"
	if what == expected:
		did["event"] = true


func _advance() -> void:
	step += 1
	did = {"p1": false, "p2": false, "event": false}
	if step >= STEPS.size():
		_finish()


func _finish() -> void:
	active = false
	_hide_ui()
	finished.emit()


## Replace {he:jump} / {she:action} with whatever that player is actually holding.
func _subst(text: String) -> String:
	for who in ["he", "she"]:
		var slot := 0 if who == "he" else 1
		for what in ["left", "right", "jump", "action", "sword", "anger", "sadness", "love"]:
			text = text.replace("{%s:%s}" % [who, what], InputSetup.key_hint(slot, what))
	return text


func _refresh() -> void:
	if not active:
		return
	var s: Dictionary = STEPS[step]
	lbl_step.text = _subst(str(s["say"]))
	lbl_keys.text = _subst(str(s["keys"]))

	# Her own tick, so she can see she did it — not wait to be told.
	if str(s["mode"]) == "both":
		lbl_ticks.text = "%s HE      %s SHE          (Tab to skip)" % [
			"✓" if did["p1"] else "○", "✓" if did["p2"] else "○"]
	else:
		lbl_ticks.text = "step %d of %d          (Tab to skip)" % [step + 1, STEPS.size()]
