extends Node
## LEVEL AUDIT — does the chapter actually work, or does it only look like it?
##
## Not a screenshot pass. This boots the real level, then interrogates the real
## colliders with real raycasts and checks every load-bearing claim in the
## design against the movement envelope simulated out of player.gd:
##
##     HE  rise 2.24   SHE rise 3.39   bow 26.0
##     thrown 18.41 plain · 27.93 with her air jump
##
## Every FAIL here is a beat that is broken in the build, whatever the design
## document says. This is the file to run after touching any geometry.

const HE_RISE := 2.24
const SHE_RISE := 3.39
const BOW := 26.0
const THROW_PLAIN := 18.41
const THROW_AIRJUMP := 27.93

var lvl: Node
var _f := 0
var _done := false
var fails := 0

func _ready() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	lvl = ps.instantiate()
	add_child(lvl)


func _process(_d: float) -> void:
	_f += 1
	if _f < 12 or _done:
		return
	_done = true
	await _audit()
	get_tree().quit(1 if fails > 0 else 0)


func _ok(label: String, cond: bool, detail: String) -> void:
	if not cond:
		fails += 1
	print(("  ok   " if cond else "  FAIL "), label, "   ", detail)


## Drop a ray from well above x and report what you land on, or NAN for a hole.
func _floor_at(x: float, from_y: float = 30.0) -> float:
	var space := lvl.get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, 0), Vector3(x, -40, 0))
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return NAN
	return float(hit["position"].y)


## The first solid thing a horizontal shot from `from` meets going `dir`.
func _shot(from: Vector3, dir: float, reach: float) -> Dictionary:
	var space := lvl.get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(reach * dir, 0, 0))
	q.exclude = [lvl.get("p1").get_rid(), lvl.get("p2").get_rid()]
	return space.intersect_ray(q)


func _audit() -> void:
	var p1: Node3D = lvl.get("p1")
	var p2: Node3D = lvl.get("p2")
	p1.set_physics_process(false)
	p2.set_physics_process(false)
	# park them somewhere harmless so their own bodies never block a probe
	p1.global_position = Vector3(-2, 0.9, 0)
	p2.global_position = Vector3(-2, 0.9, 0)

	print("\n=== FLOOR PROFILE ===")
	var profile := ""
	for x in [-4, 10, 20, 34, 44, 52, 58, 60, 62, 66, 76, 86, 90, 94, 100, 110, 114, 120, 128, 134]:
		var y := _floor_at(float(x))
		profile += "  x%d=%s" % [x, ("hole" if is_nan(y) else "%.2f" % y)]
	print(profile)

	print("\n=== BEAT 3 — THE SLAB (LOVE) must BLOCK ===")
	var slab_top := _floor_at(44.0)
	_ok("slab is taller than her jump", not is_nan(slab_top) and slab_top > SHE_RISE,
		"top %.2f vs she rises %.2f" % [slab_top, SHE_RISE])

	print("\n=== BEAT 4 — THE FOLIAGE (ANGER) must BLOCK ===")
	var fol_top := _floor_at(53.0)
	_ok("foliage is taller than her jump", not is_nan(fol_top) and fol_top > SHE_RISE,
		"top %.2f vs she rises %.2f" % [fol_top, SHE_RISE])

	print("\n=== BEAT 5 — THE CLIFF: neither of them clears it ===")
	var low := _floor_at(58.0)
	var shelf := _floor_at(66.0)
	_ok("low ground is flat at 0", absf(low) < 0.05, "%.2f" % low)
	_ok("shelf is 4.0", absf(shelf - 4.0) < 0.05, "%.2f" % shelf)
	_ok("HE cannot climb it", low + HE_RISE < shelf, "reaches %.2f, needs %.2f" % [low + HE_RISE, shelf])
	_ok("SHE cannot climb it", low + SHE_RISE < shelf, "reaches %.2f, needs %.2f" % [low + SHE_RISE, shelf])
	_ok("a plain throw puts her well over the lip", low + 6.0 > shelf, "throw apex clears easily")

	print("\n=== BEAT 5 — her shot at the step totem ===")
	# from the LOW ground she must NOT be able to reach it: the shelf is in the way
	var below := _shot(Vector3(56.0, 1.0, 0), 1.0, BOW)
	var below_totem: bool = not below.is_empty() and _is_totem(below["collider"])
	_ok("blocked from below", not below_totem,
		"hits %s" % ("nothing" if below.is_empty() else str(below["collider"].get_parent().name)))
	# from the TOP, facing back down the shelf, it must be the first thing she meets
	var above := _shot(Vector3(66.0, 4.9, 0), -1.0, BOW)
	var above_totem: bool = not above.is_empty() and _is_totem(above["collider"])
	_ok("reachable from the lip", above_totem,
		"hits %s" % ("nothing" if above.is_empty() else str(above["collider"].get_parent().name)))

	print("\n=== BEAT 5 — the step deck gets HIM up, and only just ===")
	var step: Node3D = lvl.get("step_totem")
	step.call("wake")
	await _settle()
	var deck := _floor_at(58.5, 3.6)
	_ok("deck exists over the low ground", not is_nan(deck), "top %.2f" % deck)
	_ok("HE can reach the deck from the floor", deck <= low + HE_RISE,
		"deck %.2f vs his reach %.2f" % [deck, low + HE_RISE])
	_ok("HE can reach the shelf from the deck", deck + HE_RISE >= shelf,
		"deck+rise %.2f vs shelf %.2f" % [deck + HE_RISE, shelf])
	step.call("sleep")
	await _settle()
	# NOT is_nan — the ground is still there under where the deck was. The test
	# is that what you land on has gone back to being the floor.
	var after := _floor_at(58.5, 3.6)
	_ok("deck is gone when she lets go", absf(after - low) < 0.05,
		"floor back to %.2f" % after)

	print("\n=== TUTORIAL — its last step has something to shoot ===")
	var practice: Node3D = lvl.get("practice_totem")
	_ok("a practice totem exists near the wake", practice != null,
		"at x %.1f" % (practice.global_position.x if practice else NAN))
	var tut_shot := _shot(Vector3(26.0, 1.0, 0), 1.0, BOW)
	_ok("she can hit it walking right out of camp", not tut_shot.is_empty() and _is_totem(tut_shot["collider"]),
		"hits %s" % ("nothing" if tut_shot.is_empty() else str(tut_shot["collider"].get_parent().name)))

	print("\n=== BEAT 2 — THE WELL is OPTIONAL: it must not block ===")
	var well_top := _floor_at(34.0)
	_ok("the well rim is steppable", not is_nan(well_top) and well_top < HE_RISE,
		"rim %.2f vs his rise %.2f" % [well_top, HE_RISE])

	print("\n=== BEAT 6 — the counting shelf is HERS alone ===")
	var shelf_top := _floor_at(81.0, 20.0)
	_ok("shelf top is above her jump", shelf_top > 4.0 + SHE_RISE,
		"top %.2f vs her reach from the floor %.2f" % [shelf_top, 4.0 + SHE_RISE])
	# his sword plants at his chest height and its step tops out 0.175 above that
	var sword_step := 4.0 + 0.9 + 0.175
	_ok("SHE makes it off the sword", sword_step + SHE_RISE >= shelf_top,
		"%.2f vs %.2f" % [sword_step + SHE_RISE, shelf_top])
	_ok("HE does NOT make it off the sword", sword_step + HE_RISE < shelf_top,
		"%.2f vs %.2f" % [sword_step + HE_RISE, shelf_top])
	var sword_hit := _shot(Vector3(76.6, 4.9, 0), 1.0, 9.0)
	_ok("his sword finds the shelf face", not sword_hit.is_empty(),
		"hits %s" % ("nothing" if sword_hit.is_empty() else str(sword_hit["collider"].get_parent().name)))

	print("\n=== BEAT 7 — THE CHASM ===")
	var lip_a := 0.0
	var lip_b := 0.0
	for x in range(880, 960):          # 88.0 .. 96.0
		if is_nan(_floor_at(x / 10.0)):
			lip_a = (x - 1) / 10.0
			break
	for x in range(1160, 1080, -1):    # 116.0 .. 108.0
		if is_nan(_floor_at(x / 10.0)):
			lip_b = (x + 1) / 10.0
			break
	var span := lip_b - lip_a
	print("  near lip %.1f   far lip %.1f   span %.1f" % [lip_a, lip_b, span])
	_ok("a plain throw FALLS SHORT", THROW_PLAIN < span,
		"%.2f carries vs %.1f needed" % [THROW_PLAIN, span])
	_ok("the air jump CLEARS it", THROW_AIRJUMP > span,
		"%.2f carries vs %.1f needed" % [THROW_AIRJUMP, span])
	_ok("a running jump does not", 7.23 < span, "she runs 7.23")

	print("\n=== BEAT 7 — she cannot solve it from his side ===")
	var from_near := _shot(Vector3(lip_a - 0.5, 4.9, 0), 1.0, BOW)
	var near_totem: bool = not from_near.is_empty() and _is_totem(from_near["collider"])
	_ok("bridge totem is out of range from the near lip", not near_totem,
		"nearest hit %s" % ("nothing at all" if from_near.is_empty() else str(from_near["collider"].get_parent().name)))
	var from_far := _shot(Vector3(lip_b + 2.0, 4.9, 0), 1.0, BOW)
	var far_totem: bool = not from_far.is_empty() and _is_totem(from_far["collider"])
	_ok("bridge totem IS reachable from the far lip", far_totem,
		"hits %s" % ("nothing" if from_far.is_empty() else str(from_far["collider"].get_parent().name)))

	print("\n=== BEAT 7 — the bridge actually spans the hole ===")
	var bridge: Node3D = lvl.get("bridge_totem")
	bridge.call("wake")
	await _settle()
	var gaps := 0
	var xx := lip_a
	while xx <= lip_b:
		if is_nan(_floor_at(xx, 12.0)):
			gaps += 1
		xx += 0.5
	_ok("no hole left in the deck", gaps == 0, "%d sample points still empty" % gaps)
	var deck_top := _floor_at((lip_a + lip_b) * 0.5, 12.0)
	_ok("deck is level with both lips", absf(deck_top - 4.0) < 0.35, "deck %.2f, lips 4.00" % deck_top)
	bridge.call("sleep")

	print("\n=== BEAT 8 — THE GATE ===")
	var gate: Node3D = lvl.get("gate_node")
	_ok("gate exists and blocks", gate != null and gate.global_position.x > lip_b,
		"at x %.1f" % (gate.global_position.x if gate else NAN))
	var goal: float = lvl.get("goal_x")
	_ok("there is ground to finish on", not is_nan(_floor_at(goal)),
		"goal x %.1f floor %.2f" % [goal, _floor_at(goal)])

	print("\n=== OBSTACLES WIRED ===")
	var obs: Array = lvl.get("obstacles")
	print("  registered: %d" % obs.size())
	var want := {Emotions.SADNESS: "well", Emotions.LOVE: "slab", Emotions.ANGER: "foliage"}
	for e in want:
		var found := false
		for o in obs:
			if int(o["emotion"]) == e:
				found = true
		_ok("%s is wired" % want[e], found, Emotions.name_of(e))

	print("\n=== RESULT: %s (%d failures) ===\n" % ["PASS" if fails == 0 else "FAIL", fails])


func _is_totem(col: Node) -> bool:
	var owner_node := col.get_parent()
	return owner_node != null and owner_node.has_method("wake")


func _settle() -> void:
	for i in 40:
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
