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
const AIM_MIN_DEG := 18.0       ## flattest throw
const AIM_MAX_DEG := 78.0       ## steepest throw
const AIM_SWEEP_SPEED := 62.0   ## degrees/second the aim arrow sweeps while he holds
const ARC_DOTS := 22
# ----------------------------------------------------------------------------

const SplitObjectScript := preload("res://scripts/split_object.gd")
const TotemScript := preload("res://scripts/totem.gd")

enum State { PLAYING, GATE_QUESTION, MASH_OFF, MESSAGE, COMPLETE, TALKING }

## Chapter 1, opening. Tagged by ROLE — the casting engine decides which of
## them says it. Written to be funny for eleven lines and then not.
const OPENING := [
	[Dialogue.PURIST, "...ow... what the heck??"],
	[Dialogue.KNIGHT, "You're up. Good. Great. Excellent."],
	[Dialogue.PURIST, "Who are you?"],
	[Dialogue.KNIGHT, "I was LITERALLY waiting for you to tell me!!"],
	[Dialogue.PURIST, "I don't know anything."],
	[Dialogue.KNIGHT, "Well i don't know anything too, but you look like a ..."],
	[Dialogue.PURIST, "...{them}."],
	[Dialogue.KNIGHT, "Exactly!! Just like that"],
	[Dialogue.PURIST, "Why did I say that?"],
	[Dialogue.KNIGHT, "Because it's true, {them}."],
	[Dialogue.PURIST, "You don't know that."],
	[Dialogue.KNIGHT, "I absolutely do not. Doesn't make it less true."],
	[Dialogue.PURIST, "We could be anyone."],
	[Dialogue.KNIGHT, "CORRECTION!!! We could be anyone TOGETHER. That's the part I'd focus on."],
	[Dialogue.PURIST, "That isn't focusing. That's changing the subject."],
	[Dialogue.KNIGHT, "Same muscle."],
	[Dialogue.PURIST, "...You don't know my name."],
	[Dialogue.KNIGHT, "So?"],
	[Dialogue.PURIST, "Do you know yours?"],
	[Dialogue.KNIGHT, "Nope, let's start walking"],
]

var state: int = State.PLAYING
var p1: Adventurer
var p2: Adventurer
var camera: Camera3D

var obstacles: Array = []        # each: {node, emotion, solved, label}
var gate_node: Node3D
var gate_solved := false
var goal_x := 88.0

# --- LEVEL GEOMETRY, overridable ---------------------------------------------
# A subclass (see chapter1_level.gd) sets these instead of copying the logic that
# reads them. Everything below is the grey-box prototype's own layout.
var gate_trigger_x := 65.5       ## both of them past this and the gate asks
var safe_spans := [[-20.0, 19.0], [31.0, 43.0], [61.0, 75.0]]  ## respawn ground
var kill_y := -16.0

var charge := 0.0
var message_timer := 0.0

# --- throw aiming ---
var aiming := false
var aim_deg := AIM_MIN_DEG
var aim_sweep_dir := 1.0
var arc_dots: Array = []

# --- her totems ---
var bridges: Array = []          # legacy, kept so old checks compile
var active_totem: Node3D = null
var totems: Array = []

# --- his sword ---
var sword_ledge: StaticBody3D = null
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
var lbl_pads: Label
var charge_bar: ColorRect
var lbl_charge: Label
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
var dialogue: Dialogue


func _ready() -> void:
	randomize()
	_build_world()
	_build_hud()
	question = QUESTIONS[randi() % QUESTIONS.size()]

	tutorial = Tutorial.new()
	add_child(tutorial)
	tutorial.setup(self, hud)
	p2.air_jumped.connect(func() -> void: tutorial.notify("air_jump"))
	tutorial.finished.connect(_on_tutorial_finished)

	dialogue = Dialogue.new()
	add_child(dialogue)
	dialogue.setup(hud)
	# The bubble has to know which BODY is speaking, and the roles only resolve
	# to bodies through the casting engine. This is the one place those two
	# systems meet.
	dialogue.body_for = _body_for_role
	dialogue.camera = camera
	dialogue.finished.connect(_on_dialogue_finished)
	_set_state(State.TALKING)
	dialogue.play(_opening_lines(), _opening_id())


## Overridable: the sign-off when the tutorial lets go.
func _on_tutorial_finished() -> void:
	_flash("That's everything.",
		"Go right. The wall of leaves ahead is extremely flammable.",
		State.PLAYING)


## Which body is wearing a role right now. Returns null for WORLD lines and for
## anything the casting engine has not decided, and the dialogue system falls
## back to a caption for those.
func _body_for_role(role: int) -> Node3D:
	var who := -1
	if role == Dialogue.KNIGHT:
		who = Casting.knight
	elif role == Dialogue.PURIST:
		who = Casting.purist
	if who == Casting.HE:
		return p1
	if who == Casting.SHE:
		return p2
	return null


## Overridable so a level can open with its own scene while keeping this loop.
func _opening_lines() -> Array:
	return OPENING


## Names the opening script for VO filing. See dialogue.gd.
func _opening_id() -> String:
	return "proto_open"


## Overridable: what happens when ANY dialogue finishes. The prototype only ever
## plays one script, so here it just starts the tutorial.
func _on_dialogue_finished() -> void:
	_set_state(State.PLAYING)
	tutorial.begin()


# ============================================================== WORLD BUILD ==
func _build_world() -> void:
	# ---------------------------------------------------------------- LOOK ---
	# Most of "modern side-scroller" is not model detail — it is atmosphere:
	# a real sky, graded colour, bloom, contact shadows, and haze that separates
	# the play plane from everything behind it. All of that is engine work, and
	# all of it is free. Tune these numbers; they are the mood of the game.
	var env := WorldEnvironment.new()
	var e := Environment.new()

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.26, 0.36, 0.56)
	sky_mat.sky_horizon_color = Color(0.68, 0.68, 0.72)
	sky_mat.ground_bottom_color = Color(0.22, 0.27, 0.30)
	sky_mat.ground_horizon_color = Color(0.48, 0.52, 0.55)
	sky_mat.sun_angle_max = 24.0
	sky_mat.sun_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.62
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 3.0
	e.tonemap_exposure = 0.95

	e.ssao_enabled = true            # contact shadows — grounds feet on floors
	e.ssao_intensity = 1.6
	e.ssao_radius = 0.9

	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.10
	e.glow_hdr_threshold = 0.95

	# Aerial haze. This is the single biggest depth cue in a 2.5D scene: the
	# further back a layer sits, the more it washes toward the sky.
	e.fog_enabled = true
	e.fog_light_color = Color(0.46, 0.55, 0.68)
	e.fog_light_energy = 1.0
	e.fog_density = 0.0032
	e.fog_sky_affect = 0.0
	e.fog_aerial_perspective = 0.22

	e.adjustment_enabled = true
	e.adjustment_saturation = 1.08
	e.adjustment_contrast = 1.06

	env.environment = e
	add_child(env)

	# Key light — warm, low, from behind-left so it rims the characters.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -58, 0)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_blur = 1.4
	add_child(sun)

	# Fill — cool, from the camera side, no shadow. Stops the unlit side of a
	# low-poly character from crushing to black.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-14, 32, 0)
	fill.light_color = Color(0.62, 0.72, 0.95)
	fill.light_energy = 0.55
	fill.shadow_enabled = false
	add_child(fill)

	camera = Camera3D.new()
	camera.position = Vector3(0, 2.9, 8.0)
	camera.rotation_degrees = Vector3(-7, 0, 0)   # the slight 2.5D angle
	camera.fov = 52.0
	# Depth of field on the far plane only. The play plane stays razor sharp;
	# everything behind it softens. This is the trick that makes a flat
	# side-scroller feel like it has a world behind it.
	var cam_attr := CameraAttributesPractical.new()
	cam_attr.dof_blur_far_enabled = true
	cam_attr.dof_blur_far_distance = 22.0
	cam_attr.dof_blur_far_transition = 22.0
	cam_attr.dof_blur_amount = 0.06
	camera.attributes = cam_attr
	add_child(camera)

	_build_backdrop()

	# Ground: three platforms.
	#   A: -22 → 20   (tutorial, foliage)
	#   [ sadness pit 20 → 30 ]
	#   B:  30 → 44   (heavy block, and the launch pad)
	#   [ THE BIG GAP 44 → 60 — impossible without the throw ]
	#   C:  60 → 80   (gate, goal)
	# Gap width is tuned so a flat throw falls just short and a steep one drops
	# into it: roughly 30°–55° carries, and her mid-air jump rescues near misses.
	_slab(Vector3(-1, -1, 0), Vector3(42, 2, 8), Color(0.22, 0.29, 0.24))
	_slab(Vector3(37, -1, 0), Vector3(14, 2, 8), Color(0.22, 0.29, 0.24))
	_slab(Vector3(68, -1, 0), Vector3(16, 2, 8), Color(0.22, 0.29, 0.24))

	# --- THE SWORD LEDGE: a shelf she can jump and he simply cannot ---
	# Top sits at 2.8. She clears it from flat ground (she rises 3.50).
	# He cannot (he rises 2.33) — so he buries the sword in the near face,
	# stands on that (feet at 1.18) and clears it easily. Her legs, his steel.
	_slab(Vector3(84, 0.8, 0), Vector3(16, 4, 8), Color(0.24, 0.31, 0.26))

	# --- ANGER: a wall of foliage ---
	var foliage := _slab(Vector3(14, 1.5, 0), Vector3(1.6, 5, 6), Color(0.24, 0.52, 0.26))
	obstacles.append({"node": foliage, "emotion": Emotions.ANGER, "solved": false,
		"solve_text": "The leaves catch and curl away to nothing."})

	# --- SADNESS: a pit that needs filling ---
	var water := _slab(Vector3(25, -6.0, 0), Vector3(10, 1.2, 6), Color(0.30, 0.55, 0.90))
	obstacles.append({"node": water, "emotion": Emotions.SADNESS, "solved": false,
		"rise_to": -0.5, "solve_text": "You both cry. The pit fills. It is not dignified."})

	# --- LOVE: something far too heavy ---
	var heavy := _slab(Vector3(36, 1.2, 0), Vector3(3, 4.4, 5), Color(0.55, 0.50, 0.60))
	obstacles.append({"node": heavy, "emotion": Emotions.LOVE, "solved": false,
		"move_to": Vector3(36, 8.5, 0), "solve_text": "It lifts like it weighs nothing."})

	# --- THE BIG GAP: he throws her across, she fires a line back for him ---
	# Nothing to solve here. It only opens if both of them act, in turn.
	# Her arrow bites into the sheer face of platform B across the gap, so her
	# line lands flush with both ledges and he can simply walk it.

	# --- The memory gate ---
	gate_node = _slab(Vector3(68, 2.0, 0), Vector3(1.2, 6, 6), Color(0.85, 0.78, 0.45))

	# --- Goal marker ---
	_slab(Vector3(goal_x, 4.4, 0), Vector3(2, 3.2, 2), Color(0.95, 0.90, 0.55))

	# --- TOTEMS: she wakes them, he crosses ---
	# #1 clean line of fire from platform B, spans the big gap 44 -> 60.
	var t1 = TotemScript.new()
	t1.position = Vector3(58, 1.5, 0)
	add_child(t1); t1.setup(14.0, -1)
	totems.append(t1)

	# #2 DELIBERATELY BLOCKED. A boulder sits between her and it, so the arrow
	# stops on rock. She has to be thrown up onto the shelf to get an angle.
	var t2 = TotemScript.new()
	t2.position = Vector3(74, 1.5, 0)
	add_child(t2); t2.setup(10.0, -1)
	totems.append(t2)
	_slab(Vector3(66, 0.8, 0), Vector3(2.4, 3.6, 4), Color(0.38, 0.36, 0.34))  # the blocker

	_build_arc_dots()

	_build_split_demo()

	p1 = _spawn_player(1, Vector3(0, 2, 0))
	p2 = _spawn_player(2, Vector3(3, 2, 0))

	if split_bridge:
		split_bridge.p1 = p1
		split_bridge.p2 = p2


## Depth layers. Nothing here is collidable and nothing here is gameplay — it
## exists so the play plane has a world behind it. Because these are real
## objects at real distances, the parallax is genuine perspective: it comes free
## from the camera moving, with no scrolling-layer code at all. That is the one
## thing 2.5D gives you that a 2D engine has to fake.
func _build_backdrop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260824          # fixed, so the skyline never reshuffles

	# depth, count, colour, height range, width range
	var layers := [
		{"z": -18.0, "n": 17, "col": Color(0.19, 0.29, 0.23), "h": [2.0, 5.5],   "w": [4.0, 9.0]},
		{"z": -34.0, "n": 13, "col": Color(0.23, 0.31, 0.37), "h": [6.0, 14.0],  "w": [10.0, 20.0]},
		{"z": -70.0, "n": 9,  "col": Color(0.33, 0.39, 0.49), "h": [18.0, 40.0], "w": [24.0, 44.0]},
	]
	for layer in layers:
		var z: float = layer["z"]
		for i in range(int(layer["n"])):
			var w: float = rng.randf_range(layer["w"][0], layer["w"][1])
			var h: float = rng.randf_range(layer["h"][0], layer["h"][1])
			var x: float = -40.0 + i * (150.0 / float(layer["n"])) + rng.randf_range(-6.0, 6.0)
			var col: Color = layer["col"]
			col = col.lightened(rng.randf_range(-0.08, 0.08))
			_decor(Vector3(x, h * 0.5 - 2.0, z + rng.randf_range(-3.0, 3.0)),
				Vector3(w, h, w * 0.8), col)

	# A receding ground plane, so there is never a black void between the play
	# platforms and the skyline.
	_decor(Vector3(40.0, -2.6, -40.0), Vector3(300.0, 1.2, 84.0), Color(0.17, 0.25, 0.20))

	# Foreground silhouettes — deliberately low, so they frame the bottom of the
	# frame without ever hiding a jump. Sparse on purpose.
	for i in range(14):
		var x2: float = -18.0 + i * 8.0 + rng.randf_range(-2.5, 2.5)
		var w2: float = rng.randf_range(1.6, 3.4)
		_decor(Vector3(x2, rng.randf_range(-1.4, -0.9), 3.2),
			Vector3(w2, rng.randf_range(1.4, 2.2), 1.4),
			Color(0.09, 0.12, 0.11))


func _decor(pos: Vector3, size: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = fmod(absf(pos.x) * 0.37, 0.9) - 0.45
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.95
	mi.material_override = mat
	add_child(mi)
	return mi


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


## CHAPTER 3 SPIKE — the mirror, prototyped early so it can be felt.
##
## Two pillars with a gap between them, left of the spawn. Walk LEFT to find it.
## The bridge across the gap exists only while HE is near it. She has to jump
## the first pillar and walk across a thing she cannot see, while he stands
## underneath holding it in existence. If he wanders off, it goes.
var split_bridge: Node3D

func _build_split_demo() -> void:
	_slab(Vector3(-19, 1.2, 0), Vector3(4, 4.4, 6), Color(0.30, 0.34, 0.40))
	_slab(Vector3(-5,  1.2, 0), Vector3(4, 4.4, 6), Color(0.30, 0.34, 0.40))
	_slab(Vector3(-5,  4.6, 0), Vector3(2, 2.4, 2), Color(0.95, 0.90, 0.55))  # goal marker

	split_bridge = SplitObjectScript.new()
	split_bridge.position = Vector3(-12, 3.2, 0)
	add_child(split_bridge)
	split_bridge.setup(Vector3(10, 0.5, 4),
		Color(0.55, 0.42, 0.26),          # his: a plank bridge
		Color(0.42, 0.30, 0.55),          # hers: a suggestion of one
		"A BRIDGE.", "...nothing?")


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
		State.TALKING:
			pass

	_update_hud()


func _process_playing(delta: float) -> void:
	_handle_carry(delta)
	_handle_conjure(delta)

	# Her bow — wakes a totem, and holds it woken.
	_handle_totem(delta)

	# His sword — throw it, or call it back.
	if Input.is_action_just_pressed("p1_sword"):
		if p1.has_sword:
			_throw_sword()
		else:
			_recall_sword()

	# Reaching the gate together triggers the memory gate.
	if not gate_solved and p1.global_position.x > gate_trigger_x and p2.global_position.x > gate_trigger_x:
		_begin_question()

	if gate_solved and min(p1.global_position.x, p2.global_position.x) > goal_x - 1.5:
		_set_state(State.COMPLETE)

	# Falling off the world is cheap and shared — never punishing.
	for p in [p1, p2]:
		if p.global_position.y < kill_y:
			p.velocity = Vector3.ZERO
			p.air_jumps_left = 0
			p.global_position = _respawn_point(p.global_position.x)


## Where a fallen body comes back. Overridable, because a level with more than
## one floor cannot drop everyone at y = 4 and hope.
func _respawn_point(x: float) -> Vector3:
	return Vector3(_safe_x(x), 4, 0)


## Put them back on the nearest solid ground, never further forward than they got.
func _safe_x(x: float) -> float:
	var best: float = safe_spans[0][0] + 2.0
	var best_d := INF
	for pl in safe_spans:
		var clamped: float = clampf(x, pl[0], pl[1])
		var d: float = absf(clamped - x)
		if d < best_d:
			best_d = d
			best = clamped
	return best


func _handle_carry(delta: float) -> void:
	# TAP F next to her  → pick her up.
	# HOLD F while carrying → an aim arrow sweeps through the arc.
	# RELEASE F           → throw her along it.
	if p1.carrying == null:
		aiming = false
		if Input.is_action_just_pressed("p1_action") and p1.try_carry(p2):
			tutorial.notify("carry")
			aim_deg = AIM_MIN_DEG
			aim_sweep_dir = 1.0
	else:
		if Input.is_action_pressed("p1_action"):
			aiming = true
			aim_deg += AIM_SWEEP_SPEED * aim_sweep_dir * delta
			if aim_deg >= AIM_MAX_DEG:
				aim_deg = AIM_MAX_DEG
				aim_sweep_dir = -1.0
			elif aim_deg <= AIM_MIN_DEG:
				aim_deg = AIM_MIN_DEG
				aim_sweep_dir = 1.0
		elif aiming:
			aiming = false
			p1.launch_carried(deg_to_rad(aim_deg))
			tutorial.notify("launch")

	# She can climb down herself — she is never stuck up there.
	if Input.is_action_just_pressed("p2_action") and p2.carried_by != null:
		aiming = false
		p1.drop_carried()

	_update_arc()


func _build_arc_dots() -> void:
	for i in ARC_DOTS:
		var d := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.14
		sm.height = 0.28
		d.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 0.85, 0.35)
		m.emission_enabled = true
		m.emission = Color(1, 0.8, 0.3)
		m.emission_energy_multiplier = 0.8
		d.material_override = m
		d.visible = false
		add_child(d)
		arc_dots.append(d)


## Draws where she will actually go. Same maths the physics uses, so the
## preview cannot lie to you.
func _update_arc() -> void:
	if not aiming or p1.carrying == null:
		for d in arc_dots:
			d.visible = false
		return

	var a := deg_to_rad(aim_deg)
	var v := Vector3(cos(a) * Adventurer.LAUNCH_SPEED * p1.facing,
		sin(a) * Adventurer.LAUNCH_SPEED, 0)
	var origin: Vector3 = p1.global_position + Adventurer.CARRY_OFFSET

	for i in ARC_DOTS:
		var t := 0.07 * float(i + 1)
		var pos := origin + v * t
		pos.y -= 0.5 * Adventurer.GRAVITY * t * t
		var d: MeshInstance3D = arc_dots[i]
		d.global_position = pos
		# Fade the tail so the near dots read as "now" and far ones as "maybe".
		d.visible = pos.y > -12.0
		d.scale = Vector3.ONE * (1.0 - 0.55 * float(i) / float(ARC_DOTS))


## His sword. Buried in a wall it becomes a step — his answer to the fact that
## she simply jumps higher than he does. He keeps up; he doesn't get carried.
func _throw_sword() -> void:
	var from: Vector3 = p1.global_position
	var to := from + Vector3(Adventurer.SWORD_RANGE * p1.facing, 0, 0)
	var params := PhysicsRayQueryParameters3D.create(from, to)
	params.hit_from_inside = false
	params.exclude = [p1.get_rid(), p2.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(params)

	if hit.is_empty():
		_flash("It spins off into the dark.", "Aim at a wall — the sword needs something to bite.", State.PLAYING)
		return

	var land: Vector3 = hit["position"]
	# The step juts back out towards him, out of the face it struck.
	sword_ledge = _slab(Vector3(land.x - 0.9 * p1.facing, land.y, 0),
		Vector3(1.8, 0.35, 2.4), Color(0.85, 0.85, 0.90))
	p1.has_sword = false

	sword_ledge.scale = Vector3(0.05, 1, 1)
	var t := create_tween()
	t.tween_property(sword_ledge, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tutorial.notify("sword")


## Called back to his hand. Whoever was standing on it is abruptly not.
func _recall_sword() -> void:
	if sword_ledge != null:
		sword_ledge.queue_free()
		sword_ledge = null
	p1.has_sword = true


## HER BOW — she no longer builds paths. She WAKES things.
##
## The old bow made a walkable plank anywhere within 26 units. The throw
## carries 18.6. So the bow out-ranged the throw and left a permanent two-way
## walkway, and the throw became pointless. Now the arrow only wakes a totem
## that level design already placed — and it stays woken only while she holds
## the button, which roots her. She can never cross her own platform.
##
## "Blocked" totems need no special code: this is a real raycast, so a rock in
## the line of fire IS the blocker. She has to be thrown somewhere with a
## clean angle instead.
func _totem_in_her_sights() -> Node3D:
	var from: Vector3 = p2.global_position + Vector3(0, 0.1, 0)
	var to := from + Vector3(Adventurer.BOW_RANGE * p2.facing, 0, 0)
	var params := PhysicsRayQueryParameters3D.create(from, to)
	params.hit_from_inside = false
	params.exclude = [p1.get_rid(), p2.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(params)
	if hit.is_empty():
		return null
	# The ray stops at the FIRST thing it meets. If that thing isn't a totem,
	# something is in the way — which is exactly the blocked-totem puzzle.
	var col: Node = hit["collider"]
	var owner_node: Node = col.get_parent()
	if owner_node != null and owner_node.has_method("wake"):
		return owner_node as Node3D
	return null


func _handle_totem(_delta: float) -> void:
	var holding: bool = Input.is_action_pressed("p2_action") and p2.carried_by == null

	if holding and active_totem == null:
		var t := _totem_in_her_sights()
		if t != null:
			active_totem = t
			t.call("wake")
			tutorial.notify("bow")
		elif Input.is_action_just_pressed("p2_action"):
			_flash("The arrow finds nothing.",
				"Aim at a totem. If something's in the way, get to where it isn't.",
				State.PLAYING)

	# Channelling roots her — she is holding a bow drawn. This is what stops
	# her walking across the thing she is holding up.
	p2.channelling = active_totem != null

	if active_totem != null and not holding:
		active_totem.call("sleep")
		active_totem = null
		p2.channelling = false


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
		_on_obstacle_solved(o)
		return

	_flash("You feel it together.", "Nothing here answers to " + Emotions.name_of(a).to_lower() + ".", State.PLAYING)


## Overridable. The prototype has nothing to say when a block gives way; a real
## level does.
func _on_obstacle_solved(_o: Dictionary) -> void:
	pass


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
	var active: bool = s == State.PLAYING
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
	# The pull-back is CAPPED. At the chasm they are 23 apart and the old 0.55
	# factor put the camera 20.8 units out — far enough that both players were
	# four-pixel specks in the moment the chapter asks the most of them. At 15
	# the frame is still 26 units wide, which holds the whole gap.
	var target := Vector3(mid.x, maxf(mid.y, 1.0) + 1.6,
		minf(8.0 + spread * 0.42, 15.0))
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

	lbl_charge = _mklabel(19, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_charge.position = Vector2(440, 52)
	lbl_charge.size = Vector2(400, 26)
	lbl_charge.add_theme_color_override("font_color", Color(0.85, 0.90, 1.0))
	hud.add_child(lbl_charge)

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

	# Controller readout, always on screen. If a pad isn't working you can see
	# whether the game can even see it, instead of guessing.
	lbl_pads = _mklabel(17, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_pads.position = Vector2(28, 686)
	lbl_pads.size = Vector2(900, 24)
	lbl_pads.add_theme_color_override("font_color", Color(0.62, 0.66, 0.75))
	hud.add_child(lbl_pads)

	lbl_hint = _mklabel(19, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_hint.position = Vector2(140, 630)
	lbl_hint.size = Vector2(1000, 70)
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(lbl_hint)


## The gap should teach itself. No tutorial box — just the right sentence
## at the moment you're standing there wondering.
func _contextual_hint() -> String:
	var hx: float = p1.global_position.x
	var sx: float = p2.global_position.x

	# The shelf at the end: she can jump it, he needs his sword in the face of it.
	if hx > 70.0 and p1.global_position.y < 1.6:
		if p1.has_sword:
			return "HE: face the shelf and press %s — bury the sword in it and it becomes a step." % InputSetup.key_hint(0, "sword")
		return "HE: jump onto the sword, then jump again.        (%s again calls it back to your hand.)" % InputSetup.key_hint(0, "sword")

	# She's across, he isn't: her line is the only way over.
	if sx > 59.0 and hx < 45.0:
		return "SHE: face back towards him and press %s to fire a line across." % InputSetup.key_hint(1, "action")

	# Both stood at the edge, staring at twelve metres of nothing.
	if hx > 36.0 and hx < 44.0 and sx > 34.0 and sx < 44.0 and bridges.is_empty():
		return "Too wide to jump. HE: stand at the edge, press %s to lift her, HOLD it to aim, release to throw." % InputSetup.key_hint(0, "action")

	return "HE: A/D move · W jump · F lift, hold to aim · 1/2/3 feel     ·     SHE: ←/→ move · ↑ jump · RShift hold totem · 8/9/0 feel"


func _mklabel(size: int, align: HorizontalAlignment) -> Label:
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
	backdrop.visible = state != State.PLAYING and state != State.TALKING
	# The gameplay HUD gets out of the way during story beats.
	var talking: bool = state == State.TALKING
	lbl_p1.visible = not talking
	lbl_p2.visible = not talking
	lbl_pads.visible = not talking
	lbl_hint.visible = not talking

	# Each player is shown ONLY their own feeling. Saying it out loud is the game.
	lbl_pads.text = "controllers:  " + InputSetup.pad_status
	lbl_p1.text = "HE  ›  " + Emotions.name_of(p1.current_emotion) + \
		("      [sword]" if p1.has_sword else "      [sword planted — G recalls]")
	lbl_p1.add_theme_color_override("font_color",
		Emotions.color(p1.current_emotion) if p1.current_emotion >= 0 else Color(0.7, 0.7, 0.75))
	lbl_p2.text = Emotions.name_of(p2.current_emotion) + "  ‹  SHE"
	lbl_p2.add_theme_color_override("font_color",
		Emotions.color(p2.current_emotion) if p2.current_emotion >= 0 else Color(0.7, 0.7, 0.75))

	# THE CHARGE BAR was a 400x14 grey sliver at the top of the screen with no
	# label on it, permanently visible and permanently meaningless. It now shows
	# up only when something is actually filling, says what it is, and goes gold
	# as it completes.
	var frac := clampf(charge / CHARGE_TIME, 0, 1)
	charge_bar.size.x = 400.0 * frac
	charge_bar.color = Color(0.62, 0.80, 1.0).lerp(Color(1.0, 0.86, 0.45), frac)
	var charging: bool = frac > 0.02 and state == State.PLAYING
	charge_bg.visible = charging
	charge_bar.visible = charging
	lbl_charge.visible = charging
	lbl_charge.text = "AGREEING…" if frac < 0.999 else "YES"

	match state:
		State.PLAYING:
			lbl_center.text = ""
			lbl_sub.text = ""
			var far := p1.global_position.distance_to(p2.global_position) > CONJURE_RANGE
			if p1.current_emotion >= 0 and p2.current_emotion >= 0 and far:
				lbl_hint.text = "Too far apart to conjure — get close to each other."
			elif tutorial != null and tutorial.active:
				lbl_hint.text = ""   # one instruction at a time; the tutorial owns the screen
			elif aiming:
				lbl_hint.text = "Release %s to throw her.        SHE: press %s in the air to jump again." % [InputSetup.key_hint(0,"action"), InputSetup.key_hint(1,"jump")]
			else:
				lbl_hint.text = _contextual_hint()
		State.GATE_QUESTION:
			lbl_center.text = "THE GATE ASKS"
			lbl_sub.text = str(question["text"])
			for i in option_labels.size():
				option_labels[i].text = "%d\n%s" % [i + 1, str(question["options"][i])]
				option_labels[i].add_theme_color_override("font_color", Color(0.88, 0.88, 0.92))
			var status := PackedStringArray()
			status.append("HE: LOCKED IN" if locks[0] != -1 else "HE: choosing…")
			status.append("SHE: LOCKED IN" if locks[1] != -1 else "SHE: choosing…")
			lbl_hint.text = "Pick in secret — HE: %s   ·   SHE: %s        " % [InputSetup.HINTS[2]["opts"] if InputSetup.he_device["kind"]=="pad" else InputSetup.HINTS[int(InputSetup.he_device["id"])]["opts"], InputSetup.HINTS[2]["opts"] if InputSetup.she_device["kind"]=="pad" else InputSetup.HINTS[int(InputSetup.she_device["id"])]["opts"]] + "   ·   ".join(status)
		State.MASH_OFF:
			lbl_center.text = "YOU DISAGREE"
			lbl_sub.text = "Whoever fights harder decides what happened."
			var total: int = mash_counts[0] + mash_counts[1]
			var mash_frac := 0.5 if total == 0 else float(mash_counts[0]) / float(total)
			mash_bar.size.x = 800.0 * clampf(mash_frac, 0.03, 0.97)
			lbl_hint.text = "MASH!   HE: %s   ·   SHE: %s   —   %.1fs" % [InputSetup.key_hint(0,"action"), InputSetup.key_hint(1,"action"), maxf(mash_time, 0.0)]
		State.COMPLETE:
			lbl_center.text = "END OF PROTOTYPE"
			lbl_sub.text = "You made it here by agreeing on how to feel. R to restart."
			lbl_hint.text = ""
