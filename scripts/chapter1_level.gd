extends "res://scripts/game.gd"
## CHAPTER 1 — the level.
##
## Until this file existed the project had two worlds that had never met:
## game.gd's grey-box prototype, where every mechanic works, and
## scenes/chapter1.tscn, a night camp with no collision and no gameplay at all.
## This is the seam.
##
## It EXTENDS game.gd rather than replacing it, so every system already proven
## in the prototype — carry, throw, bow/totem, sword, conjure, the memory gate,
## the mash-off, the HUD, the dialogue — arrives here untouched. What this file
## overrides is the WORLD: instead of building slabs it instances the baked camp
## and hands those same systems real coordinates.
##
## The prototype still exists at scenes/prototype.tscn. Do not delete it: when a
## mechanic misbehaves here, the first question is always "does it misbehave in
## the grey box too", and that question needs somewhere to be asked.
##
##
## THE NINE BEATS, and the measurement behind each one.
##
## Every distance below came from simulating player.gd's _physics_process frame
## by frame at 1/60 in the engine's own order of operations — not from algebra
## on the constants, which lies by a few percent, and a few percent is the
## difference between "only the throw works" and "she can just jump it".
##
##     HE   rise 2.24   running gap 5.83
##     SHE  rise 3.39   running gap 7.23
##     THROWN, best plain arc (45 deg)     18.41
##     THROWN + her air jump (35 deg)      27.93
##     bow 26.00 · sword plant 9.00 · carry 2.60 · conjure 5.00
##
##   0  WAKE        x   9   walk. Nothing to solve. The fire is already in frame.
##   1  THE FIRE    x  20   the hook: it is lit, and this camp is empty.
##   2  THE WELL    x  34   SADNESS. Optional — ruled by Arinze. Costs nothing
##                          to fail, which is what makes it the teaching one.
##   3  THE SLAB    x  44   LOVE. BLOCKS. 3.9 high, above both of them.
##   4  THE FOLIAGE x  53   ANGER. BLOCKS. 4.2 high.
##   5  THE CLIFF   x  61   4.0. He rises 2.24, she rises 3.39. NEITHER clears
##                          it. He throws her up; she cannot come back down to
##                          him; she wakes the totem on the lip and its deck
##                          gives him a step at 2.05. She is rooted while she
##                          holds it, so it is his climb, not hers.
##   6  TALLY TREE  x  76   HIS SWORD. The marks are cut at 3.2-5.2 up the
##                          trunk. The shelf beside it tops out 4.1 above the
##                          floor — she rises 3.39 and cannot reach. His sword
##                          planted in the face gives a step at ~5.08, from
##                          which she makes 8.46 and he makes 7.32. She goes up
##                          alone. She is the one who counts them.
##   7  THE CHASM   x  92   20.0 wide. A plain throw carries 18.41 and falls
##                          1.6 short. Her air jump is the only way across.
##                          The far totem sits at 120 — 29 from the near lip,
##                          past her 26 bow range — so she cannot solve it from
##                          his side. She has to be over there first.
##   8  THE GATE    x 128   the questionnaire, and canon gets decided.
##
## See art/level-spine.png.

const SET := "res://scenes/chapter1.tscn"

## Where things actually are. Read off chapter1_build.gd — NOT retyped from the
## design map, because the map is a proposal and the builder is the truth. Move
## a prop in the builder and move it here too.
const X_TENT     := 13.0
const X_FIRE     := 20.0
const X_CUPS     := 24.2
const X_WELL     := 34.0
const X_SLAB     := 44.0
const X_FOLIAGE  := 53.0
const X_CLIFF    := 61.0
const X_BOOTS    := 63.5
const X_TALLY    := 76.0
const X_SHELF    := 81.0     ## the counting shelf, his sword beat
const X_BEDROLLS := 86.3
const X_CHASM_A  := 92.0
const X_CHASM_B  := 112.0
const X_GATE     := 128.0

const SHELF_TOP := 4.0
const WALL_LEFT := -6.0

var set_root: Node3D
var _opening_done := false
var beats: Array = []

var step_totem: Node3D          ## beat 5 — the deck that gets HIM up the cliff
var bridge_totem: Node3D        ## beat 7 — the deck that gets HIM over the chasm
var practice_totem: Node3D      ## so the tutorial's last step is answerable
var crossed := false            ## has the chasm ever actually been bridged


# ============================================================== WORLD BUILD ==
func _build_world() -> void:
	# The set brings its own WorldEnvironment (night sky shader, moonlight,
	# fog), its own camera, and collision on the terrain and on the props that
	# need it. None of that is rebuilt here — it is authored content now, and it
	# stays authored.
	var ps: PackedScene = load(SET)
	set_root = ps.instantiate() as Node3D
	# chapter1_play.gd is the free-roam viewer: it spawns its OWN pair of bodies
	# and drives the camera. Both jobs belong to this script now, so the viewer
	# script comes off before the scene ever enters the tree.
	set_root.set_script(null)
	add_child(set_root)

	camera = set_root.get_node("Camera3D") as Camera3D

	goal_x = X_GATE + 6.0
	gate_trigger_x = X_GATE - 3.0
	safe_spans = [[-4.0, 90.0], [114.0, 136.0]]
	kill_y = -14.0

	_wall("BoundaryLeft", Vector3(WALL_LEFT, 3.0, 0), Vector3(1.0, 10.0, 12.0))
	_wall("BoundaryRight", Vector3(138.0, SHELF_TOP + 3.0, 0), Vector3(1.0, 10.0, 12.0))

	_build_arc_dots()
	_build_obstacles()
	_build_totems()
	_build_gate()

	# THE WAKE, at x 9.
	#
	# Not at the bedrolls: the bedrolls are beat 7, and finding your own bed at
	# the END of the walk is the chapter's last turn of the knife.
	#
	# And not at x 2 either, which is where this sat first. At 2 they wake in
	# closed woods with the camp entirely off-screen — twenty lines of opening
	# dialogue spoken to a wall of trees. At 9 the lean-to is already in frame
	# and the firelight is bleeding in past it, so the first image of the game
	# is a camp with a fire burning in it. The hook is on screen before either
	# of them says a word about it.
	p1 = _spawn_player(1, Vector3(7.4, 0.9, 0))
	p2 = _spawn_player(2, Vector3(10.6, 0.9, 0))

	_build_beats()
	_build_pair_light()
	_build_listen_light()


# ================================================================ OBSTACLES ==
## The three feelings, pointed at three objects that already carry story.
##
## Arinze's ruling: only ONE is optional. The well is free and the slab stops
## you dead. So the teaching ramp is exactly one beat long, and then the game
## starts asking.
func _build_obstacles() -> void:
	var well := set_root.get_node_or_null("Camp/DryWell_obj08/Water")
	if well != null:
		obstacles.append({
			"node": well, "emotion": Emotions.SADNESS, "solved": false,
			# the shaft floor is at -3.0; this brings the water to just under
			# the coping, where you can finally see your own face in it
			"rise_to": 0.42,
			"solve_text": "The shaft fills. Neither of you looks away in time.",
			"beat": WELL_SOLVED_LINES, "beat_x": X_WELL, "beat_id": "ch1_well",
		})

	# The whole rock goes up, collider and all. The thing pinned UNDER it is a
	# sibling node on purpose, so it stays exactly where it has been lying.
	var rock := set_root.get_node_or_null("Camp/HeavySlab_obj06/Rock")
	if rock != null:
		obstacles.append({
			"node": rock, "emotion": Emotions.LOVE, "solved": false,
			"move_to": Vector3(0, 9.0, 0),
			"solve_text": "It lifts like it weighs nothing. Of course it does.",
			"beat": SLAB_SOLVED_LINES, "beat_x": X_SLAB, "beat_id": "ch1_slab",
		})

	var foliage := set_root.get_node_or_null("Camp/Foliage_obj07")
	if foliage != null:
		obstacles.append({
			"node": foliage, "emotion": Emotions.ANGER, "solved": false,
			"solve_text": "The leaves catch and curl away to nothing.",
			"beat": FOLIAGE_SOLVED_LINES, "beat_x": X_FOLIAGE, "beat_id": "ch1_foliage",
		})


## An obstacle giving way is a story beat, not just a door opening. The flash
## text lands first; this arms the conversation behind it.
func _on_obstacle_solved(o: Dictionary) -> void:
	if not o.has("beat"):
		return
	beats.append({"x": float(o["beat_x"]), "id": str(o.get("beat_id", "ch1_solved")),
		"fired": false, "lines": o["beat"]})


# =================================================================== TOTEMS ==
func _build_totems() -> void:
	# --- PRACTICE, x 30. ---
	# The tutorial's last step asks her to wake a totem and hold it. The nearest
	# real one is at the cliff, which she cannot reach until beat 5 — so without
	# this the tutorial hard-stops on its final instruction with nothing on
	# screen to shoot. It also does what a tutorial object should: it puts the
	# verb somewhere failing it costs nothing.
	practice_totem = _totem("PracticeTotem", Vector3(30, 0.9, 0), 6.0, -1, 0.0)

	# --- BEAT 5, on the lip of the cliff at x 62. ---
	# Post 4.0 -> 5.8, so her arrow finds it at chest height (4.9) FROM THE TOP
	# and nowhere else: standing below, her shot at y 1.0 hits the face of the
	# shelf itself. She has to be thrown up before this totem exists for her.
	#
	# Its deck hangs DOWN and back over the low ground, topping out at 2.05 —
	# under his 2.24 rise from the floor, and high enough that 2.05 + 2.24 =
	# 4.29 clears the 4.0 lip. Two margins of about two-tenths of a unit. That
	# is the whole beat, and it is why the deck needed its own drop.
	step_totem = _totem("StepTotem", Vector3(62.0, 4.9, 0), 5.6, -1, -1.975)

	# --- BEAT 7, far side of the chasm at x 120. ---
	# 28.5 of deck reaches back from 119.6 to 91.1 and lands flush with both
	# lips. The post is 29 units from the near lip — past her 26 bow range — so
	# there is no shot at it from his side. She goes over first or nobody goes.
	bridge_totem = _totem("BridgeTotem", Vector3(120.0, 4.9, 0), 28.5, -1, 0.0)
	bridge_totem.connect("woken", func() -> void: crossed = true)


func _totem(nm: String, pos: Vector3, span: float, dir: int, drop: float) -> Node3D:
	var t: Node3D = TotemScript.new()
	t.position = pos
	add_child(t)
	t.name = nm
	t.call("setup", span, dir, drop)
	totems.append(t)
	return t


# ===================================================================== GATE ==
## The gateposts are in the set as dressing; the thing that MOVES is gameplay,
## so it is built here. _open_gate() in game.gd tweens it up 7.5 and that is all
## it has ever needed to do.
func _build_gate() -> void:
	var body := StaticBody3D.new()
	body.position = Vector3(X_GATE, SHELF_TOP + 2.8, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.9, 5.6, 6.8)
	cs.shape = bs
	body.add_child(cs)

	# It should read as the PRISON's smaller cousin — same dark stone, same one
	# warm seam — because that is what it is. The thing on the horizon holds a
	# memory shut; this one wants one before it opens.
	_gate_slab(body, Vector3.ZERO, Vector3(0.9, 5.6, 6.8), Color(0.11, 0.12, 0.16), 0.0)
	_gate_slab(body, Vector3(0.28, 0, 0), Vector3(0.5, 5.2, 0.9), Color(0.72, 0.62, 0.34), 1.5)
	for sgn in [-1.0, 1.0]:
		_gate_slab(body, Vector3(0.24, 0, sgn * 1.15), Vector3(0.4, 4.8, 0.7),
			Color(0.42, 0.38, 0.26), 0.25)
		_gate_slab(body, Vector3(0.20, 0, sgn * 2.5), Vector3(0.3, 4.4, 1.1),
			Color(0.17, 0.18, 0.23), 0.0)
	_gate_slab(body, Vector3(0.1, 2.5, 0), Vector3(1.3, 0.7, 7.4), Color(0.20, 0.21, 0.27), 0.0)

	add_child(body)
	body.name = "MemoryGate"
	gate_node = body


func _gate_slab(parent: Node3D, pos: Vector3, size: Vector3, col: Color, glow: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.8
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.84, 0.46)
		mat.emission_energy_multiplier = glow
	mi.material_override = mat
	parent.add_child(mi)


## An invisible collider. The camp has no map edges in the fiction, so the level
## needs walls where the fiction has none.
func _wall(nm: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	body.name = nm
	return body


# ========================================================= "IT IS LISTENING" ==
## THE MISSING AFFORDANCE.
##
## Arinze walked up to the slab and asked "what even is this rock, we can't
## interact with it" — and he was right, even though the mechanic works. Every
## test I had written proved the SYSTEM: the obstacle is registered, it is in
## range, agreeing on the feeling lifts it. Not one of them asked the only
## question that matters at the moment a player is standing in front of it:
## does anything on screen say this object is listening?
##
## Nothing did. It is a dark rock in a dark wood, identical in every way to the
## twenty dark rocks that are scenery. The verb was invisible.
##
## So an unsolved obstacle now announces itself when BOTH of them are close
## enough for it to answer: a cool light comes up on it and breathes. It says
## "here, and you are both near enough" — and deliberately says nothing about
## WHICH feeling, because guessing that out loud together is the whole game.
var listen_light: OmniLight3D
var _listening: Dictionary = {}
var _listen_t := 0.0

const LISTEN_COLOR := Color(0.62, 0.80, 1.0)

func _build_listen_light() -> void:
	listen_light = OmniLight3D.new()
	listen_light.light_color = LISTEN_COLOR
	listen_light.light_energy = 0.0
	listen_light.omni_range = 9.0
	listen_light.omni_attenuation = 1.4
	listen_light.shadow_enabled = false
	add_child(listen_light)
	listen_light.name = "ListenLight"


## The nearest thing that could answer right now: unsolved, and close enough to
## the pair's midpoint that _resolve_conjure would actually reach it. Same test
## the solve uses, so the light can never lie about whether it would work.
func _obstacle_near() -> Dictionary:
	if p1 == null or p2 == null:
		return {}
	if p1.global_position.distance_to(p2.global_position) > CONJURE_RANGE:
		return {}
	var mid := (p1.global_position + p2.global_position) * 0.5
	var best := {}
	var best_d := INF
	for o in obstacles:
		if o["solved"]:
			continue
		var d: float = absf((o["node"] as Node3D).global_position.x - mid.x)
		if d <= OBSTACLE_REACH and d < best_d:
			best_d = d
			best = o
	return best


func _update_listening(delta: float) -> void:
	if listen_light == null:
		return
	_listening = _obstacle_near()
	var want := 0.0
	if not _listening.is_empty() and state == State.PLAYING:
		var n: Node3D = _listening["node"]
		# sit the light just in front of and above the object, camera side
		listen_light.global_position = n.global_position + Vector3(0, 1.6, 2.6)
		_listen_t += delta
		# breathing, not blinking — a blink reads as an error, a breath reads as
		# something alive waiting for you
		want = 2.6 + sin(_listen_t * 2.4) * 1.1
		# and it brightens as the two of you agree, so the charge has a presence
		# in the WORLD and not only in a bar at the top of the screen
		want += 6.0 * clampf(charge / CHARGE_TIME, 0.0, 1.0)
	else:
		_listen_t = 0.0
	listen_light.light_energy = lerpf(listen_light.light_energy, want,
		clampf(delta * 6.0, 0, 1))


# ============================================================== PAIR LIGHT ==
## MEASURED, then fixed.
##
## At the wake, the two of them rendered at 0.012 relative luminance against a
## ground of 0.012 — figure-against-ground 1.00 : 1. That is not "dark", it is
## absent: the only pixels above the background were the gold on the braces and
## two specks of eye highlight.
##
## The fix is NOT to raise the night. Night was asked for and the night is good.
## It is a small cool light that travels with the pair, thrown from the camera
## side so it catches them rather than the floor — and masked so it can only
## touch them. A light affects an instance only where (cull_mask & layers) is
## non-zero, so the two bodies get render layer 2 on top of layer 1 and this
## light is masked to layer 2 alone. It cannot reach a single tree, rock or inch
## of path.
##
## Measured again after: characters 0.012 -> 0.043 (x3.5), background x1.005,
## figure-against-ground 1.00 -> 1.50. The moon and the campfire still light
## them normally. Only they come up out of the dark.
var pair_light: OmniLight3D

const PAIR_LIGHT_AHEAD := Vector3(0.0, 1.9, 3.4)

func _build_pair_light() -> void:
	pair_light = OmniLight3D.new()
	pair_light.light_color = Color(0.72, 0.82, 1.0)
	pair_light.light_energy = 4.5
	pair_light.omni_range = 9.5
	pair_light.omni_attenuation = 2.0      # falls off fast, so it is never a torch
	pair_light.shadow_enabled = false
	pair_light.light_cull_mask = 2
	add_child(pair_light)
	pair_light.name = "PairLight"
	_put_on_layer(p1, 2)
	_put_on_layer(p2, 2)


## OR a render layer into every visual under a node. The character rig builds
## its meshes in _ready, so this runs after the body is in the tree.
func _put_on_layer(n: Node, bit: int) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers |= bit
	for c in n.get_children():
		_put_on_layer(c, bit)


func _process(delta: float) -> void:
	super._process(delta)
	_update_listening(delta)
	if pair_light != null and p1 != null and p2 != null:
		var mid := (p1.global_position + p2.global_position) * 0.5
		pair_light.global_position = mid + PAIR_LIGHT_AHEAD


# ================================================================= RESPAWN ==
## The prototype dropped everyone at y = 4 because it had one floor. This level
## has three and a hole.
##
## The rule that matters: until the chasm has ACTUALLY been bridged, a fall puts
## you back on the near side, whichever lip you were closest to. Without that,
## a throw that falls short drops her into the chasm and the respawn hands her
## the far side for free — the hardest beat in the chapter solved by missing it.
func _respawn_point(x: float) -> Vector3:
	if not crossed:
		return Vector3(clampf(x, -4.0, 88.0), _floor_of(clampf(x, -4.0, 88.0)) + 3.0, 0)
	var sx := _safe_x(x)
	return Vector3(sx, _floor_of(sx) + 3.0, 0)


func _floor_of(x: float) -> float:
	return SHELF_TOP if x >= X_CLIFF else 0.0


# =================================================================== BEATS ==
## A beat is a place on the path that says something once.
##
## Both of them have to be there. That is not decoration: the whole game is two
## people looking at the same object at the same time, and a story beat one of
## them walked past alone is a story beat only one of them is in.
func _build_beats() -> void:
	# The "id" is not decoration. It is what a recorded take gets filed under —
	# res://audio/vo/ch1_fire_04.ogg is line 4 of the fire beat, on every
	# machine, for ever. Renaming one of these orphans its audio.
	beats = [
		{"x": X_TENT,     "id": "ch1_tent",    "fired": false, "lines": TENT_LINES},
		{"x": X_FIRE,     "id": "ch1_fire",    "fired": false, "lines": FIRE_LINES},
		{"x": X_CUPS,     "id": "ch1_cups",    "fired": false, "lines": CUPS_LINES},
		{"x": X_BOOTS,    "id": "ch1_boots",   "fired": false, "lines": BOOTS_LINES, "solo": 2, "y_at_least": 3.0},
		{"x": X_TALLY,    "id": "ch1_tally",   "fired": false, "lines": TALLY_LINES},
		{"x": X_SHELF,    "id": "ch1_count",   "fired": false, "lines": COUNT_LINES, "solo": 2, "y_at_least": 7.6},
		{"x": X_BEDROLLS, "id": "ch1_beds",    "fired": false, "lines": BEDROLL_LINES},
		{"x": X_CHASM_B + 2.0, "id": "ch1_crossed", "fired": false, "lines": CROSSED_LINES, "solo": 2},
	]


## NEAR = the one who arrives. FAR = the other one, who has to be close enough
## that the line isn't being spoken to an empty stretch of path.
const BEAT_NEAR := 2.4
const BEAT_FAR := 9.0

func _check_beats() -> void:
	if dialogue != null and dialogue.active:
		return
	for b in beats:
		if b["fired"]:
			continue
		if not _beat_ready(b):
			continue
		b["fired"] = true
		# NOT State.TALKING. A beat plays while they keep walking — that is the
		# whole reason the dialogue moved into bubbles over their heads. The
		# opening is the one scene that still takes control, because twenty
		# lines of it is a cutscene and should read like one.
		dialogue.play(b["lines"], str(b.get("id", "ch1_beat")), true)
		return


## Most beats want both of them standing there. Three do not: her boots, the
## counting shelf and the far lip of the chasm are places only SHE can be, and
## the whole point of those moments is that she is up there on her own.
func _beat_ready(b: Dictionary) -> bool:
	var bx: float = b["x"]
	if b.has("solo"):
		var who: Adventurer = p2 if int(b["solo"]) == 2 else p1
		if absf(who.global_position.x - bx) > BEAT_NEAR + 1.6:
			return false
		if b.has("y_at_least") and who.global_position.y < float(b["y_at_least"]):
			return false
		return true
	var d1: float = absf(p1.global_position.x - bx)
	var d2: float = absf(p2.global_position.x - bx)
	return minf(d1, d2) <= BEAT_NEAR and maxf(d1, d2) <= BEAT_FAR


func _process_playing(delta: float) -> void:
	super._process_playing(delta)
	_check_beats()


## The opening hands control to the tutorial. Every beat after it just hands
## control back.
func _on_dialogue_finished() -> void:
	_set_state(State.PLAYING)
	if not _opening_done:
		_opening_done = true
		tutorial.begin()


## Chapter 1's opening script, named for VO filing.
func _opening_id() -> String:
	return "ch1_open"


func _on_tutorial_finished() -> void:
	_flash("That's everything.",
		"Go right. Whatever is still standing out there, the two of you knew it once.",
		State.PLAYING)


# ================================================================== HINTS ====
## The gap teaches itself. No tutorial box — just the right sentence at the
## moment you are standing there wondering. These are ordered from the far end
## backwards, so the most specific situation always wins.
func _contextual_hint() -> String:
	# NOTHING outranks standing in front of something that can answer you.
	if not _listening.is_empty():
		if charge > 0.05:
			return "You are agreeing. KEEP HOLDING."
		return "It is listening. Both of you HOLD a feeling — and neither of you can see what the other picked, so say it out loud."
	var hx: float = p1.global_position.x
	var sx: float = p2.global_position.x
	var hy: float = p1.global_position.y
	var sy: float = p2.global_position.y

	# --- beat 7: she is over the chasm and he is not ---
	if sx > X_CHASM_B and hx < X_CHASM_A:
		return "SHE: walk to the totem, face it and hold %s. The deck it holds out is his bridge — and you cannot walk your own." % InputSetup.key_hint(1, "action")
	if hx > X_BEDROLLS - 4.0 and hx < X_CHASM_A and sx < X_CHASM_A and not crossed:
		return "Twenty metres of nothing. A throw alone falls short. HE: press %s to lift her, hold to aim — SHE: press %s in mid-air." % [InputSetup.key_hint(0, "action"), InputSetup.key_hint(1, "jump")]

	# --- beat 6: the counting shelf ---
	if hx > X_TALLY - 3.0 and hx < X_SHELF + 4.0 and hy > 3.0 and sy < 7.0:
		if p1.has_sword:
			return "Those marks are cut too high to count. HE: face the rock and press %s — the sword becomes a step." % InputSetup.key_hint(0, "sword")
		return "SHE: up the sword, then jump again — that ledge is yours, not his.        (%s calls the sword back.)" % InputSetup.key_hint(0, "sword")

	# --- beat 5: he is under the cliff, she is over it ---
	if sy > 3.0 and hy < 2.5 and hx > X_FOLIAGE:
		return "SHE: face back along the cliff and hold %s on the totem — it holds a step out for him." % InputSetup.key_hint(1, "action")
	if hx > X_FOLIAGE + 3.0 and hy < 2.5 and sy < 2.5:
		return "Four metres of rock. Neither of you jumps that. HE: press %s to lift her, HOLD to aim, release to throw." % InputSetup.key_hint(0, "action")

	# --- the three feelings ---
	# Approach cues — these play BEFORE they are close enough to each other for
	# anything to answer, so they are about getting the two of them together.
	if hx > X_FOLIAGE - 9.0 and hx < X_FOLIAGE + 2.0:
		return "A wall of leaves, and nothing behind it. STAND NEXT TO EACH OTHER — it only answers the two of you."
	if hx > X_SLAB - 9.0 and hx < X_SLAB + 2.0:
		return "Something is pinned under that rock. STAND NEXT TO EACH OTHER."
	if hx > X_WELL - 8.0 and hx < X_WELL + 5.0:
		return "A dry well. Nothing makes you walk over to it — that is rather the point."

	return "HE: A/D move · W jump · F lift, hold to aim · G sword · 1/2/3 feel     ·     SHE: ←/→ move · ↑ jump · RShift hold totem · 8/9/0 feel"


# ================================================================ THE LINES ==
## Tagged by ROLE. The casting engine decides which body says them — see
## dialogue.gd. Write once, cast itself.

## [structure] the lean-to at x 13. Light. This is still the funny part.
const TENT_LINES := [
	[Dialogue.KNIGHT, "A TENT. Shelter. We are doing extremely well."],
	[Dialogue.PURIST, "It's collapsed on one side."],
	[Dialogue.KNIGHT, "It's doing extremely well FOR A TENT."],
]

## [obj-02] the fire ring at x 20. THE HOOK.
##
## Canon: this camp has been empty since the blast. The fire is lit. Arinze
## ruled that is not an oversight and not atmosphere — somebody lit it. The
## eleven funny lines stop here.
const FIRE_LINES := [
	[Dialogue.PURIST, "That's a fire."],
	[Dialogue.KNIGHT, "That's a FIRE! Someone out here is civilised. Possibly us."],
	[Dialogue.PURIST, "It's burning."],
	[Dialogue.KNIGHT, "That is broadly what they do, {them}."],
	[Dialogue.PURIST, "No. Burning. Not embers. Someone put wood on it."],
	[Dialogue.KNIGHT, "..."],
	[Dialogue.KNIGHT, "Recently."],
	[Dialogue.PURIST, "Recently."],
	[Dialogue.KNIGHT, "Okay. So we're not the first ones here."],
	[Dialogue.PURIST, "Or we're not alone here."],
	[Dialogue.KNIGHT, "I liked mine better."],
	[Dialogue.PURIST, "Whose camp is this?"],
	[Dialogue.KNIGHT, "Let's keep walking, {them}."],
]

## [obj-01] two cups, one on its side, at x 24.2. Memory arrives uninvited.
const CUPS_LINES := [
	[Dialogue.PURIST, "Two cups."],
	[Dialogue.KNIGHT, "Two of us. Two cups. Frankly that's good news."],
	[Dialogue.PURIST, "One of them's on its side."],
	[Dialogue.KNIGHT, "So somebody stood up in a hurry."],
	[Dialogue.PURIST, "..."],
	[Dialogue.PURIST, "The one still standing is mine."],
	[Dialogue.KNIGHT, "What?"],
	[Dialogue.PURIST, "I don't know how I know that. I just went to pick it up."],
	[Dialogue.KNIGHT, "...Don't say things like that in your normal voice."],
]

## [obj-08] the well fills. The optional one — most players will never see this.
const WELL_SOLVED_LINES := [
	[Dialogue.KNIGHT, "Well. That's horrifying and also quite pretty."],
	[Dialogue.PURIST, "It came all the way up."],
	[Dialogue.KNIGHT, "Don't look in it."],
	[Dialogue.PURIST, "Why not?"],
	[Dialogue.KNIGHT, "Because I did, and I didn't know the face."],
	[Dialogue.PURIST, "..."],
	[Dialogue.PURIST, "Neither did I."],
	[Dialogue.KNIGHT, "Right. Well. Onward, then. Briskly."],
]

## [obj-06] the weight comes off the thing under it.
##
## CANON PIN: Arinze has not ruled on what is pinned. Nobody here names it, and
## nothing in this scene depends on what it turns out to be — so whatever he
## decides later still drops straight in.
const SLAB_SOLVED_LINES := [
	[Dialogue.PURIST, "There's something under it."],
	[Dialogue.KNIGHT, "Leave it."],
	[Dialogue.PURIST, "You said that very fast."],
	[Dialogue.KNIGHT, "I said it at a normal speed."],
	[Dialogue.PURIST, "You knew it was under there."],
	[Dialogue.KNIGHT, "I did not know. I just wasn't surprised. Those are different."],
	[Dialogue.PURIST, "Are they?"],
	[Dialogue.KNIGHT, "...Let's keep moving."],
]

## [obj-07] the wall of leaves goes up. Nothing is behind it.
const FOLIAGE_SOLVED_LINES := [
	[Dialogue.KNIGHT, "HA! Did you see that? We are a menace."],
	[Dialogue.PURIST, "There's nothing behind it."],
	[Dialogue.KNIGHT, "There's a path behind it."],
	[Dialogue.PURIST, "I mean nobody planted it and nobody cut it. It just grew across."],
	[Dialogue.KNIGHT, "So?"],
	[Dialogue.PURIST, "So it's been long enough for a wall of leaves to grow across the way out."],
	[Dialogue.KNIGHT, "..."],
	[Dialogue.KNIGHT, "The fire's still lit though."],
	[Dialogue.PURIST, "I know."],
]

## [obj-03] SHE ALONE, on the lip of the cliff, having just been thrown.
const BOOTS_LINES := [
	[Dialogue.PURIST, "Boots."],
	[Dialogue.KNIGHT, "What? I can't see you!"],
	[Dialogue.PURIST, "A pair of boots. Set down neatly, side by side, at the edge."],
	[Dialogue.KNIGHT, "Whose?"],
	[Dialogue.PURIST, "They're my size."],
	[Dialogue.KNIGHT, "Lots of people are your size."],
	[Dialogue.PURIST, "Nobody takes their boots off at the edge of a drop and then leaves."],
	[Dialogue.KNIGHT, "...Can you get back down?"],
	[Dialogue.PURIST, "No."],
]

## [obj-12] the tally tree, seen from the floor. They can see marks. Not how many.
const TALLY_LINES := [
	[Dialogue.KNIGHT, "Someone's been at this tree with a knife."],
	[Dialogue.PURIST, "Those are counts."],
	[Dialogue.KNIGHT, "Counts of what?"],
	[Dialogue.PURIST, "I can't tell from here. They're cut too high."],
	[Dialogue.KNIGHT, "Too high for what? Nobody's that tall."],
	[Dialogue.PURIST, "No. They're not."],
]

## [obj-12b] SHE ALONE, up on the counting shelf. The chapter's payload.
const COUNT_LINES := [
	[Dialogue.PURIST, "Forty-one."],
	[Dialogue.KNIGHT, "Forty-one what?"],
	[Dialogue.PURIST, "Just forty-one. Cut one at a time — they're not the same depth."],
	[Dialogue.KNIGHT, "Days?"],
	[Dialogue.PURIST, "Maybe."],
	[Dialogue.KNIGHT, "Forty-one days is a long time to wait for someone."],
	[Dialogue.PURIST, "It's also a long time to be gone."],
	[Dialogue.KNIGHT, "..."],
	[Dialogue.KNIGHT, "Come down."],
]

## [obj-04] the bedrolls. The distance between them IS the beat.
const BEDROLL_LINES := [
	[Dialogue.KNIGHT, "Beds!"],
	[Dialogue.PURIST, "Two of them."],
	[Dialogue.KNIGHT, "Two of them. Us. Obviously us. Everything here is us."],
	[Dialogue.PURIST, "They're a long way apart."],
	[Dialogue.KNIGHT, "It's a big camp."],
	[Dialogue.PURIST, "It's four metres. There's a fire at one end and a well at the other and the two beds are four metres apart."],
	[Dialogue.KNIGHT, "People move in their sleep."],
	[Dialogue.PURIST, "Not that far. Not on purpose."],
	[Dialogue.KNIGHT, "...We don't know it was on purpose."],
	[Dialogue.PURIST, "No. We don't know anything. That's the whole problem, isn't it."],
]

## SHE ALONE, across the chasm, with him on the far side.
const CROSSED_LINES := [
	[Dialogue.KNIGHT, "Are you across?"],
	[Dialogue.PURIST, "I'm across."],
	[Dialogue.KNIGHT, "Good. Great. Wonderful. Don't do that again."],
	[Dialogue.PURIST, "There's a gate up here."],
	[Dialogue.KNIGHT, "A gate to what?"],
	[Dialogue.PURIST, "It's got writing on it."],
	[Dialogue.KNIGHT, "Well what does it say?"],
	[Dialogue.PURIST, "...It's asking us a question."],
	[Dialogue.KNIGHT, "Get me over there."],
]
