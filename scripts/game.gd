extends Node3D
## Remember Us — M1 prototype orchestrator.
##
## Builds the grey-box test level in code (deliberately: every tuning number is
## in one place, so you can change a value, hit F5, and feel the difference).
## Real editor-authored scenes arrive at M2.
##
## What this prototype exists to answer:
##   Is it FUN for two real people to argue out loud about how to feel?

# ---------------------------------------------------------------- TUNING ----
const CONJURE_RANGE := 5.0      ## how close they must be to conjure together
const CHARGE_TIME := 0.85       ## seconds of both-channeling before it resolves
const OBSTACLE_REACH := 7.0     ## how near an obstacle must be to respond
const MASH_WINDOW := 5.0        ## fixed window — NOT first-to-fill (Remote Play fairness)
const MESSAGE_TIME := 2.6
# ----------------------------------------------------------------------------

enum State { PLAYING, GATE_QUESTION, MASH_OFF, MESSAGE, COMPLETE }

var state: int = State.PLAYING
var p1: Adventurer
var p2: Adventurer
var camera: Camera3D

var obstacles: Array = []        # each: {node, emotion, solved, label}
var gate_node: Node3D
var gate_solved := false
var goal_x := 58.0

var charge := 0.0
var message_timer := 0.0
var _pending_state: int = State.PLAYING

# --- memory gate state ---
var question := {}
var locks := [-1, -1]            # locked-in answer index per player, -1 = not locked
var mash_counts := [0, 0]
var mash_time := 0.0
var mash_winner := -1

# --- HUD ---
var hud: CanvasLayer
var lbl_p1: Label
var lbl_p2: Label
var lbl_center: Label
var lbl_sub: Label
var lbl_hint: Label
var charge_bar: ColorRect
var charge_bg: ColorRect
var backdrop: ColorRect
var mash_bar: ColorRect
var mash_bg: ColorRect
var option_labels: Array = []

const QUESTIONS := [
	{
		"text": "Who is more likely to say something they don't mean when angry?",
		"options": ["He is", "She is", "Both, honestly", "Neither of us"],
	},
	{
		"text": "Who would remember the other's coffee order?",
		"options": ["He would", "She would", "Both", "Neither"],
	},
	{
		"text": "Who apologises first after a fight?",
		"options": ["He does", "She does", "Whoever caves", "Nobody does"],
	},
]


var tutorial: Tutorial


func _ready() -> void:
	randomize()
	_build_world()
	_build_hud()
	question = QUESTIONS[randi() % QUESTIONS.size()]

	tutorial = Tutorial.new()
	add_child(tutorial)
	tutorial.setup(self, hud)
	tutorial.finished.connect(func() -> void:
		_flash("That's everything.",
			"Go right. The wall of leaves ahead is extremely flammable.",
			State.PLAYING))


# ============================================================== WORLD BUILD ==
func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.13, 0.14, 0.20)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.58, 0.70)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

	camera = Camera3D.new()
	camera.position = Vector3(0, 4.5, 13)
	camera.rotation_degrees = Vector3(-7, 0, 0)   # the slight HD-2D angle
	add_child(camera)

	# Ground segments — the gap between 22 and 30 is the sadness pit.
	_slab(Vector3(-6, -1, 0), Vector3(60, 2, 8), Color(0.34, 0.40, 0.34))
	_slab(Vector3(43, -1, 0), Vector3(36, 2, 8), Color(0.34, 0.40, 0.34))

	# --- ANGER: a wall of foliage ---
	var foliage := _slab(Vector3(14, 1.5, 0), Vector3(1.6, 5, 6), Color(0.24, 0.52, 0.26))
	obstacles.append({"node": foliage, "emotion": Emotions.ANGER, "solved": false,
		"solve_text": "The leaves catch and curl away to nothing."})

	# --- SADNESS: a pit that needs filling ---
	var water := _slab(Vector3(26, -6.0, 0), Vector3(9, 1.2, 6), Color(0.30, 0.55, 0.90))
	obstacles.append({"node": water, "emotion": Emotions.SADNESS, "solved": false,
		"rise_to": -0.4, "solve_text": "You both cry. The pit fills. It is not dignified."})

	# --- LOVE: something far too heavy ---
	var heavy := _slab(Vector3(38, 1.2, 0), Vector3(3, 4.4, 5), Color(0.55, 0.50, 0.60))
	obstacles.append({"node": heavy, "emotion": Emotions.LOVE, "solved": false,
		"move_to": Vector3(38, 8.5, 0), "solve_text": "It lifts like it weighs nothing."})

	# --- The memory gate ---
	gate_node = _slab(Vector3(48, 2.0, 0), Vector3(1.2, 6, 6), Color(0.85, 0.78, 0.45))

	# --- Goal marker ---
	_slab(Vector3(goal_x, 0.6, 0), Vector3(2, 3.2, 2), Color(0.95, 0.90, 0.55))

	p1 = _spawn_player(1, Vector3(0, 2, 0))
	p2 = _spawn_player(2, Vector3(3, 2, 0))


func _slab(pos: Vector3, size: Vector3, col: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	return body


func _spawn_player(index: int, pos: Vector3) -> Adventurer:
	var p := Adventurer.new()
	p.player_index = index
	p.position = pos
	add_child(p)
	return p


# ================================================================ MAIN LOOP ==
func _process(delta: float) -> void:
	if Input.is_action_just_pressed("quit_game"):
		get_tree().quit()
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return

	_update_camera(delta)

	match state:
		State.PLAYING:
			_process_playing(delta)
		State.GATE_QUESTION:
			_process_question()
		State.MASH_OFF:
			_process_mash(delta)
		State.MESSAGE:
			message_timer -= delta
			if message_timer <= 0.0:
				_set_state(_pending_state)
		State.COMPLETE:
			pass

	_update_hud()


func _process_playing(delta: float) -> void:
	_handle_carry()
	_handle_conjure(delta)

	# Reaching the gate together triggers the memory gate.
	if not gate_solved and p1.global_position.x > 45.5 and p2.global_position.x > 45.5:
		_begin_question()

	if gate_solved and min(p1.global_position.x, p2.global_position.x) > goal_x - 1.5:
		_set_state(State.COMPLETE)

	# Falling off the world is cheap and shared — never punishing.
	for p in [p1, p2]:
		if p.global_position.y < -14.0:
			p.velocity = Vector3.ZERO
			p.global_position = Vector3(clamp(p.global_position.x, -4, 44), 4, 0)


func _handle_carry() -> void:
	# He carries her. Pressing action again LAUNCHES her — his strength plus
	# her jump reaches what neither of them can alone.
	if Input.is_action_just_pressed("p1_action"):
		if p1.carrying != null:
			p1.release_carry(true)
			tutorial.notify("launch")
		elif p1.try_carry(p2):
			tutorial.notify("carry")
	# She can drop out of the carry herself — she is never cargo.
	if Input.is_action_just_pressed("p2_action") and p2.carried_by != null:
		p1.release_carry(false)


func _handle_conjure(delta: float) -> void:
	var both_channeling: bool = p1.current_emotion >= 0 and p2.current_emotion >= 0
	var close_enough: bool = p1.global_position.distance_to(p2.global_position) <= CONJURE_RANGE

	if both_channeling and close_enough:
		charge += delta
		if charge >= CHARGE_TIME:
			_resolve_conjure(p1.current_emotion, p2.current_emotion)
			charge = 0.0
	else:
		charge = maxf(0.0, charge - delta * 2.0)


func _resolve_conjure(a: int, b: int) -> void:
	if a != b:
		tutorial.notify("conjure_mismatch")
		var res: Array = Emotions.mismatch_result(a, b)
		_flash(res[0], res[1], State.PLAYING)
		return

	tutorial.notify("conjure_match")

	# They agreed. Does anything nearby respond to that feeling?
	var mid := (p1.global_position + p2.global_position) * 0.5
	for o in obstacles:
		if o["solved"] or o["emotion"] != a:
			continue
		var node: Node3D = o["node"]
		if absf(node.global_position.x - mid.x) > OBSTACLE_REACH:
			continue
		o["solved"] = true
		_apply_solve(o)
		_flash(Emotions.name_of(a) + ".", str(o["solve_text"]), State.PLAYING)
		return

	_flash("You feel it together.", "Nothing here answers to " + Emotions.name_of(a).to_lower() + ".", State.PLAYING)


func _apply_solve(o: Dictionary) -> void:
	var node: Node3D = o["node"]
	var tween := create_tween()
	if o.has("rise_to"):
		tween.tween_property(node, "position:y", float(o["rise_to"]), 0.9) \
			.set_trans(Tween.TRANS_SINE)
	elif o.has("move_to"):
		tween.tween_property(node, "position", o["move_to"], 1.1) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		tween.tween_property(node, "scale", Vector3(1, 0.02, 1), 0.55)
		tween.parallel().tween_property(node, "position:y", node.position.y - 2.0, 0.55)
		tween.tween_callback(func() -> void:
			var col := node.get_child(0) as CollisionShape3D
			if col:
				col.disabled = true)


# ============================================================ MEMORY GATE ====
func _begin_question() -> void:
	locks = [-1, -1]
	_set_state(State.GATE_QUESTION)


func _process_question() -> void:
	# Direct key → option. No cursor is ever drawn, so neither of you can see
	# what the other is picking. You have to actually not know.
	for i in 2:
		if locks[i] != -1:
			continue
		for opt in question["options"].size():
			if Input.is_action_just_pressed("p%d_opt_%d" % [i + 1, opt + 1]):
				locks[i] = opt
				break

	if locks[0] != -1 and locks[1] != -1:
		if locks[0] == locks[1]:
			gate_solved = true
			_open_gate()
			_flash("Agreed.", "\"" + str(question["options"][locks[0]]) + "\" — and the way opens.", State.PLAYING)
		else:
			_begin_mash()


func _open_gate() -> void:
	var t := create_tween()
	t.tween_property(gate_node, "position:y", gate_node.position.y + 7.5, 0.8) \
		.set_trans(Tween.TRANS_SINE)


# ============================================================== MASH-OFF =====
func _begin_mash() -> void:
	mash_counts = [0, 0]
	mash_time = MASH_WINDOW
	mash_winner = -1
	_set_state(State.MASH_OFF)


func _process_mash(delta: float) -> void:
	mash_time -= delta
	for i in 2:
		var pre := "p%d_" % (i + 1)
		if Input.is_action_just_pressed(pre + "action") or Input.is_action_just_pressed(pre + "jump"):
			mash_counts[i] += 1

	# FIXED WINDOW, not first-to-fill: over Remote Play the remote partner's
	# clicks travel the internet, and a race would quietly favour the host.
	if mash_time <= 0.0:
		if mash_counts[0] == mash_counts[1]:
			mash_winner = randi() % 2
		else:
			mash_winner = 0 if mash_counts[0] > mash_counts[1] else 1
		gate_solved = true
		_open_gate()
		var who := "HE" if mash_winner == 0 else "SHE"
		var ans := str(question["options"][locks[mash_winner]])
		_flash(who + " WON THE ARGUMENT.",
			"\"" + ans + "\" is now what happened. It was not decided by the truth.",
			State.PLAYING)


# ================================================================== HELPERS ==
func _set_state(s: int) -> void:
	state = s
	var active := s == State.PLAYING
	p1.set_physics_process(active)
	p2.set_physics_process(active)
	if not active:
		p1.velocity = Vector3.ZERO
		p2.velocity = Vector3.ZERO


func _flash(title: String, sub: String, next_state: int) -> void:
	lbl_center.text = title
	lbl_sub.text = sub
	message_timer = MESSAGE_TIME
	_pending_state = next_state
	_set_state(State.MESSAGE)


func _update_camera(delta: float) -> void:
	var mid := (p1.global_position + p2.global_position) * 0.5
	var spread := absf(p1.global_position.x - p2.global_position.x)
	var target := Vector3(mid.x, maxf(mid.y, 1.0) + 2.6, 13.0 + spread * 0.5)
	camera.position = camera.position.lerp(target, clampf(delta * 4.0, 0, 1))


# ====================================================================== HUD ==
func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)

	# Dimmer behind every overlay state, so text is always readable over the scene.
	backdrop = ColorRect.new()
	backdrop.color = Color(0.05, 0.05, 0.09, 0.82)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(backdrop)

	lbl_p1 = _mklabel(24, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_p1.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lbl_p1.position = Vector2(28, 20)
	lbl_p1.size = Vector2(420, 40)
	hud.add_child(lbl_p1)

	lbl_p2 = _mklabel(24, HORIZONTAL_ALIGNMENT_RIGHT)
	lbl_p2.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	lbl_p2.position = Vector2(-448, 20)
	lbl_p2.size = Vector2(420, 40)
	hud.add_child(lbl_p2)

	charge_bg = ColorRect.new()
	charge_bg.color = Color(1, 1, 1, 0.13)
	charge_bg.position = Vector2(440, 78)
	charge_bg.size = Vector2(400, 14)
	hud.add_child(charge_bg)

	charge_bar = ColorRect.new()
	charge_bar.color = Color(1, 1, 1, 0.9)
	charge_bar.position = Vector2(440, 78)
	charge_bar.size = Vector2(0, 14)
	hud.add_child(charge_bar)

	lbl_center = _mklabel(46, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_center.position = Vector2(140, 240)
	lbl_center.size = Vector2(1000, 60)
	hud.add_child(lbl_center)

	lbl_sub = _mklabel(24, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_sub.position = Vector2(140, 310)
	lbl_sub.size = Vector2(1000, 90)
	lbl_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(lbl_sub)

	for i in 4:
		var l := _mklabel(25, HORIZONTAL_ALIGNMENT_CENTER)
		l.position = Vector2(100 + i * 270, 420)
		l.size = Vector2(250, 120)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hud.add_child(l)
		option_labels.append(l)

	# Tug-of-war: her colour is the whole bar, his fills over it from the left.
	mash_bg = ColorRect.new()
	mash_bg.color = Color(0.75, 0.40, 0.52)
	mash_bg.position = Vector2(240, 420)
	mash_bg.size = Vector2(800, 48)
	hud.add_child(mash_bg)

	mash_bar = ColorRect.new()
	mash_bar.color = Color(0.29, 0.47, 0.75)
	mash_bar.position = Vector2(240, 420)
	mash_bar.size = Vector2(400, 48)
	hud.add_child(mash_bar)

	lbl_hint = _mklabel(19, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_hint.position = Vector2(140, 630)
	lbl_hint.size = Vector2(1000, 70)
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(lbl_hint)


func _mklabel(size: int, align: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = align
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _update_hud() -> void:
	var showing_question := state == State.GATE_QUESTION
	var showing_mash := state == State.MASH_OFF

	for i in option_labels.size():
		option_labels[i].visible = showing_question
	mash_bg.visible = showing_mash
	mash_bar.visible = showing_mash
	charge_bg.visible = state == State.PLAYING
	charge_bar.visible = state == State.PLAYING
	backdrop.visible = state != State.PLAYING

	# Each player is shown ONLY their own feeling. Saying it out loud is the game.
	lbl_p1.text = "HE  ›  " + Emotions.name_of(p1.current_emotion)
	lbl_p1.add_theme_color_override("font_color",
		Emotions.color(p1.current_emotion) if p1.current_emotion >= 0 else Color(0.7, 0.7, 0.75))
	lbl_p2.text = Emotions.name_of(p2.current_emotion) + "  ‹  SHE"
	lbl_p2.add_theme_color_override("font_color",
		Emotions.color(p2.current_emotion) if p2.current_emotion >= 0 else Color(0.7, 0.7, 0.75))

	charge_bar.size.x = 400.0 * clampf(charge / CHARGE_TIME, 0, 1)

	match state:
		State.PLAYING:
			lbl_center.text = ""
			lbl_sub.text = ""
			var far := p1.global_position.distance_to(p2.global_position) > CONJURE_RANGE
			if p1.current_emotion >= 0 and p2.current_emotion >= 0 and far:
				lbl_hint.text = "Too far apart to conjure — get close to each other."
			elif tutorial != null and tutorial.active:
				lbl_hint.text = ""   # one instruction at a time; the tutorial owns the screen
			else:
				lbl_hint.text = "HE: A/D move · W jump · F carry+launch · 1/2/3 feel     ·     SHE: ←/→ move · ↑ jump · RShift · 8/9/0 feel"
		State.GATE_QUESTION:
			lbl_center.text = "THE GATE ASKS"
			lbl_sub.text = str(question["text"])
			for i in option_labels.size():
				option_labels[i].text = "%d\n%s" % [i + 1, str(question["options"][i])]
				option_labels[i].add_theme_color_override("font_color", Color(0.88, 0.88, 0.92))
			var status := PackedStringArray()
			status.append("HE: LOCKED IN" if locks[0] != -1 else "HE: choosing…")
			status.append("SHE: LOCKED IN" if locks[1] != -1 else "SHE: choosing…")
			lbl_hint.text = "Pick in secret — HE presses 1-4, SHE presses 7-0.        " + "   ·   ".join(status)
		State.MASH_OFF:
			lbl_center.text = "YOU DISAGREE"
			lbl_sub.text = "Whoever fights harder decides what happened."
			var total: int = mash_counts[0] + mash_counts[1]
			var frac := 0.5 if total == 0 else float(mash_counts[0]) / float(total)
			mash_bar.size.x = 800.0 * clampf(frac, 0.03, 0.97)
			lbl_hint.text = "MASH!   HE: F   ·   SHE: RShift   —   %.1fs" % maxf(mash_time, 0.0)
		State.COMPLETE:
			lbl_center.text = "END OF PROTOTYPE"
			lbl_sub.text = "You made it here by agreeing on how to feel. R to restart."
			lbl_hint.text = ""
