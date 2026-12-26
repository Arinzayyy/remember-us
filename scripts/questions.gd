extends Node
## The pre-game "Most Likely To" questionnaire.
##
## It plays as a party game. It is not one — it is casting the story. Both
## partners answer in secret and simultaneously; agreement becomes canon, and
## disagreement goes to a tug-of-war, so whoever fights harder decides what is
## true. Exactly as it works at the memory gates later, because it is the
## same rule: when a couple disagrees about who they are, canon goes to the
## one who fights hardest, not to the truth.
##
## Nothing is revealed at the end. They find out in Chapter 4.

const MASH_WINDOW := 5.0

enum Phase { ASKING, MASH, NAMING, DONE }

var phase: int = Phase.ASKING
var index: int = 0
var locks := [-1, -1]
var mash_counts := [0, 0]
var mash_time := 0.0
var settle := 0.0

# --- dog naming ---
const ROWS := [
	"ABCDEFG", "HIJKLMN", "OPQRSTU", "VWXYZ'-",
]
const MAX_NAME := 12
var cur_row := 0
var cur_col := 0
var typed := ""
var prev_nav := {"l": false, "r": false, "u": false, "d": false, "ok": false, "alt": false}

# --- UI ---
var lbl_title: Label
var lbl_q: Label
var lbl_he: Label
var lbl_she: Label
var lbl_status: Label
var lbl_hint: Label
var lbl_progress: Label
var mash_bg: ColorRect
var mash_bar: ColorRect
var panel_he: ColorRect
var panel_she: ColorRect
var key_labels: Array = []
var lbl_typed: Label


func _ready() -> void:
	Casting.reset()
	_build_ui()
	_refresh()


# ====================================================================== UI ==
func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.11, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	lbl_title = _lbl(30, Vector2(140, 56), Vector2(1000, 44))
	lbl_title.text = "BEFORE WE BEGIN"
	lbl_title.add_theme_color_override("font_color", Color(0.72, 0.76, 0.86))
	add_child(lbl_title)

	lbl_progress = _lbl(19, Vector2(140, 96), Vector2(1000, 30))
	lbl_progress.add_theme_color_override("font_color", Color(0.55, 0.58, 0.68))
	add_child(lbl_progress)

	lbl_q = _lbl(38, Vector2(120, 160), Vector2(1040, 150))
	lbl_q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(lbl_q)

	panel_he = ColorRect.new()
	panel_he.color = Color(0.29, 0.47, 0.75, 0.30)
	panel_he.position = Vector2(160, 350)
	panel_he.size = Vector2(400, 120)
	add_child(panel_he)

	panel_she = ColorRect.new()
	panel_she.color = Color(0.75, 0.40, 0.52, 0.30)
	panel_she.position = Vector2(720, 350)
	panel_she.size = Vector2(400, 120)
	add_child(panel_she)

	lbl_he = _lbl(40, Vector2(160, 385), Vector2(400, 60))
	lbl_he.text = "HE"
	lbl_he.add_theme_color_override("font_color", Color(0.62, 0.80, 1.0))
	add_child(lbl_he)

	lbl_she = _lbl(40, Vector2(720, 385), Vector2(400, 60))
	lbl_she.text = "SHE"
	lbl_she.add_theme_color_override("font_color", Color(1.0, 0.68, 0.80))
	add_child(lbl_she)

	mash_bg = ColorRect.new()
	mash_bg.color = Color(0.75, 0.40, 0.52)
	mash_bg.position = Vector2(240, 534)
	mash_bg.size = Vector2(800, 46)
	mash_bg.visible = false
	add_child(mash_bg)

	mash_bar = ColorRect.new()
	mash_bar.color = Color(0.29, 0.47, 0.75)
	mash_bar.position = Vector2(240, 534)
	mash_bar.size = Vector2(400, 46)
	mash_bar.visible = false
	add_child(mash_bar)

	lbl_status = _lbl(24, Vector2(140, 486), Vector2(1000, 40))
	add_child(lbl_status)

	# --- naming keyboard ---
	lbl_typed = _lbl(46, Vector2(140, 300), Vector2(1000, 64))
	lbl_typed.visible = false
	add_child(lbl_typed)

	for r in ROWS.size():
		for c in ROWS[r].length():
			var k := _lbl(30, Vector2(430 + c * 60, 380 + r * 52), Vector2(50, 44))
			k.text = ROWS[r][c]
			k.visible = false
			add_child(k)
			key_labels.append(k)
	for extra in ["SPACE", "DELETE", "DONE"]:
		var k := _lbl(24, Vector2(0, 0), Vector2(180, 40))
		k.text = extra
		k.visible = false
		add_child(k)
		key_labels.append(k)

	lbl_hint = _lbl(20, Vector2(140, 652), Vector2(1000, 60))
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(lbl_hint)


func _lbl(size: int, pos: Vector2, dim: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = dim
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


# =================================================================== LOOP ===
func _process(delta: float) -> void:
	if settle > 0.0:
		settle -= delta
		if settle <= 0.0:
			_next_question()
		return

	# --- DEV SHORTCUT: Tab (or Start) fills plausible answers and skips ahead.
	# Testing the opening scene shouldn't cost twelve questions every run.
	# REMOVE BEFORE RELEASE.
	if phase != Phase.DONE and Input.is_action_just_pressed("skip_tutorial"):
		for q in Casting.QUESTIONS:
			if not Casting.answers.has(q["id"]):
				Casting.record(q["id"], randi() % 2, false)
		typed = "PICKLE"
		_finish()
		return

	match phase:
		Phase.ASKING: _ask()
		Phase.MASH: _mash(delta)
		Phase.NAMING: _name_dog()
		Phase.DONE: pass
	_refresh()


func _ask() -> void:
	# Each partner presses their own option 1 (HE) or option 2 (SHE), in secret.
	for i in 2:
		if locks[i] != -1:
			continue
		if Input.is_action_just_pressed("p%d_opt_1" % (i + 1)):
			locks[i] = Casting.HE
		elif Input.is_action_just_pressed("p%d_opt_2" % (i + 1)):
			locks[i] = Casting.SHE

	if locks[0] != -1 and locks[1] != -1:
		if locks[0] == locks[1]:
			Casting.record(_q()["id"], locks[0], false)
			settle = 0.5
		else:
			mash_counts = [0, 0]
			mash_time = MASH_WINDOW
			phase = Phase.MASH


func _mash(delta: float) -> void:
	mash_time -= delta
	for i in 2:
		var p := "p%d_" % (i + 1)
		if Input.is_action_just_pressed(p + "action") or Input.is_action_just_pressed(p + "jump"):
			mash_counts[i] += 1

	# Fixed window, not first-to-fill — the same fairness rule as in-level.
	if mash_time <= 0.0:
		var winner := 0
		if mash_counts[0] == mash_counts[1]:
			winner = randi() % 2
		elif mash_counts[1] > mash_counts[0]:
			winner = 1
		# Recorded as CONTESTED: this canon was won, not agreed.
		Casting.record(_q()["id"], locks[winner], true)
		settle = 1.1
		phase = Phase.ASKING


func _next_question() -> void:
	index += 1
	locks = [-1, -1]
	if index >= Casting.QUESTIONS.size():
		phase = Phase.NAMING


func _q() -> Dictionary:
	return Casting.QUESTIONS[index]


# ============================================================== DOG NAMING ==
func _name_dog() -> void:
	var l := _nav("left")
	var r := _nav("right")
	var u := _nav("jump")
	var d := _nav("down")
	var ok := _nav("action")
	var alt := _nav("sword")

	if l and not prev_nav["l"]:
		cur_col -= 1
	if r and not prev_nav["r"]:
		cur_col += 1
	if u and not prev_nav["u"]:
		cur_row -= 1
	if d and not prev_nav["d"]:
		cur_row += 1
	cur_row = clampi(cur_row, 0, ROWS.size())        # last row = the three big keys
	var width: int = 3 if cur_row == ROWS.size() else ROWS[cur_row].length()
	cur_col = clampi(cur_col, 0, width - 1)

	if ok and not prev_nav["ok"]:
		_press_key()
	# Shortcut: sword/Y deletes, so nobody has to hunt for it.
	if alt and not prev_nav["alt"] and typed.length() > 0:
		typed = typed.substr(0, typed.length() - 1)

	prev_nav = {"l": l, "r": r, "u": u, "d": d, "ok": ok, "alt": alt}


func _press_key() -> void:
	if cur_row < ROWS.size():
		if typed.length() < MAX_NAME:
			typed += ROWS[cur_row][cur_col]
		return
	match cur_col:
		0:
			if typed.length() < MAX_NAME:
				typed += " "
		1:
			if typed.length() > 0:
				typed = typed.substr(0, typed.length() - 1)
		2:
			_finish()


func _finish() -> void:
	var clean := typed.strip_edges()
	Casting.dog_name = clean if clean != "" else "Biscuit"
	Casting.finalize()
	phase = Phase.DONE
	lbl_hint.text = ""
	lbl_status.text = ""
	lbl_q.text = "Alright.\nLet's go."
	await get_tree().create_timer(1.4).timeout
	get_tree().change_scene_to_file("res://scenes/main.tscn")


## Either player can drive the keyboard.
##
## NOTE the phrasing on screen: "What's a good name for a dog?" — NOT "what is
## your dog called". It has to read as one more idle party question. They are
## naming someone real, casually, for fun, and they will not find that out for
## three hours. Do not make this question look important.
func _nav(what: String) -> bool:
	return Input.is_action_pressed("p1_" + what) or Input.is_action_pressed("p2_" + what)


# ================================================================== RENDER ==
func _refresh() -> void:
	var asking := phase == Phase.ASKING or phase == Phase.MASH
	panel_he.visible = asking
	panel_she.visible = asking
	lbl_he.visible = asking
	lbl_she.visible = asking
	mash_bg.visible = phase == Phase.MASH
	mash_bar.visible = phase == Phase.MASH
	lbl_typed.visible = phase == Phase.NAMING
	for k in key_labels:
		k.visible = phase == Phase.NAMING

	match phase:
		Phase.ASKING:
			lbl_progress.text = "%d of %d" % [index + 1, Casting.QUESTIONS.size()]
			lbl_q.text = str(_q()["text"])
			if settle > 0.0:
				lbl_status.text = "Agreed."
				lbl_hint.text = ""
			else:
				var st := PackedStringArray()
				st.append("HE: locked in" if locks[0] != -1 else "HE: choosing…")
				st.append("SHE: locked in" if locks[1] != -1 else "SHE: choosing…")
				lbl_status.text = "   ·   ".join(st)
				lbl_hint.text = "Answer in secret — neither of you can see what the other picked.\nHE: %s for HE, %s for SHE     ·     SHE: %s for HE, %s for SHE" % [
					InputSetup.key_hint(0, "anger"), InputSetup.key_hint(0, "sadness"),
					InputSetup.key_hint(1, "anger"), InputSetup.key_hint(1, "sadness")]
		Phase.MASH:
			lbl_progress.text = "%d of %d" % [index + 1, Casting.QUESTIONS.size()]
			lbl_status.text = "YOU DISAGREE — whoever fights harder decides."
			var total: int = mash_counts[0] + mash_counts[1]
			var frac := 0.5 if total == 0 else float(mash_counts[0]) / float(total)
			mash_bar.size.x = 800.0 * clampf(frac, 0.03, 0.97)
			lbl_hint.text = "MASH!   HE: %s   ·   SHE: %s   —   %.1fs" % [
				InputSetup.key_hint(0, "action"), InputSetup.key_hint(1, "action"),
				maxf(mash_time, 0.0)]
		Phase.NAMING:
			lbl_progress.text = "last one"
			lbl_q.text = "What's a good name for a dog?"
			lbl_typed.text = typed + ("_" if int(Time.get_ticks_msec() / 400.0) % 2 == 0 else " ")
			_draw_keyboard()
			lbl_status.text = ""
			lbl_hint.text = "Either of you can type.   Move with your stick or arrows, %s to pick a letter, %s to delete." % [
				InputSetup.key_hint(0, "action"), InputSetup.key_hint(0, "sword")]
		Phase.DONE:
			lbl_progress.text = ""


func _draw_keyboard() -> void:
	var i := 0
	for r in ROWS.size():
		for c in ROWS[r].length():
			var k: Label = key_labels[i]
			var on: bool = (r == cur_row and c == cur_col)
			k.add_theme_color_override("font_color",
				Color(1, 0.92, 0.55) if on else Color(0.66, 0.68, 0.76))
			i += 1
	var big := ["SPACE", "DELETE", "DONE"]
	for j in big.size():
		var k: Label = key_labels[i + j]
		k.position = Vector2(400 + j * 200, 588)
		var on: bool = (cur_row == ROWS.size() and cur_col == j)
		k.add_theme_color_override("font_color",
			Color(1, 0.92, 0.55) if on else Color(0.66, 0.68, 0.76))
