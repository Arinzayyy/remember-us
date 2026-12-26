extends Node
## Does agreeing on a feeling ACTUALLY move the thing?
##
## The audit proves the obstacles are registered and the geometry blocks. That
## is not the same claim as "holding LOVE next to the slab lifts it". This walks
## the whole path — two bodies in range, both channelling, the charge filling,
## the solve firing, the collider moving out of the way — for all three.

var lvl: Node
var _f := 0
var _done := false
var fails := 0

const CASES := [
	["THE WELL  (SADNESS)", 34.0, Emotions.SADNESS, "Camp/DryWell_obj08/Water"],
	["THE SLAB  (LOVE)",    44.0, Emotions.LOVE,    "Camp/HeavySlab_obj06/Rock"],
	["THE FOLIAGE (ANGER)", 53.0, Emotions.ANGER,   "Camp/Foliage_obj07"],
]

func _ready() -> void:
	lvl = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(lvl)


func _process(_d: float) -> void:
	_f += 1
	if _f < 10 or _done:
		return
	_done = true
	await _run()
	get_tree().quit(1 if fails > 0 else 0)


func _ok(label: String, cond: bool, detail: String) -> void:
	if not cond:
		fails += 1
	print(("  ok   " if cond else "  FAIL "), label, "  ", detail)


func _run() -> void:
	var p1: Node3D = lvl.get("p1")
	var p2: Node3D = lvl.get("p2")
	# get out of the opening and out of the tutorial's way
	var dlg: Node = lvl.get("dialogue")
	if dlg: dlg.set("active", false)
	var tut: Node = lvl.get("tutorial")
	if tut: tut.set("active", false)
	for b in lvl.get("beats"):
		b["fired"] = true
	lvl.call("_set_state", 0)

	for c in CASES:
		var x: float = c[1]
		var target: Node3D = lvl.get("set_root").get_node_or_null(c[3])
		var before: Vector3 = target.global_position
		var col_before := _solid_at(x)

		p1.global_position = Vector3(x - 3.0, 1.0, 0)
		p2.global_position = Vector3(x - 1.6, 1.0, 0)
		p1.velocity = Vector3.ZERO
		p2.velocity = Vector3.ZERO

		print("\n--- %s ---" % c[0])
		var apart := p1.global_position.distance_to(p2.global_position)
		_ok("they are close enough to conjure", apart <= lvl.CONJURE_RANGE,
			"%.2f apart, limit %.2f" % [apart, lvl.CONJURE_RANGE])
		_ok("the object is within reach of the midpoint",
			absf(before.x - (p1.global_position.x + p2.global_position.x) * 0.5) <= lvl.OBSTACLE_REACH,
			"%.2f away, limit %.2f" % [absf(before.x - (p1.global_position.x + p2.global_position.x) * 0.5), lvl.OBSTACLE_REACH])

		# BOTH HOLD THE SAME FEELING.
		#
		# NOT by assigning current_emotion — player.gd re-reads it from the input
		# every single physics frame, so an injected value is wiped before the
		# conjure ever sees it. That was the first version of this test and it
		# reported three false failures. Press the actual actions instead, which
		# also puts the key BINDINGS under test, which is the thing a player is
		# really relying on.
		var act: String = ["anger", "sadness", "love"][int(c[2])]
		Input.action_press("p1_" + act)
		Input.action_press("p2_" + act)
		for i in 14:
			await get_tree().physics_frame
			await get_tree().process_frame
		_ok("the game sees BOTH of them channelling it",
			int(p1.get("current_emotion")) == int(c[2]) and int(p2.get("current_emotion")) == int(c[2]),
			"he=%d she=%d want=%d" % [int(p1.get("current_emotion")), int(p2.get("current_emotion")), int(c[2])])
		Input.action_release("p1_" + act)
		Input.action_release("p2_" + act)
		# WAIT OUT THE FLASH. Solving fires _flash(), which puts the game in
		# MESSAGE for 2.6s and disables both players' physics — so _read_emotion
		# stops running and current_emotion stays frozen at whatever the last
		# case pressed. The second and third cases here reported "he=1 she=1
		# want=2" for exactly that reason, and it was the test leaking, not the
		# game. Wait until the loop is genuinely back in PLAYING.
		# Solving also ARMS a story beat, which goes to TALKING and waits for a
		# button nobody is here to press. Clear them and force the loop back.
		var guard := 0
		while int(lvl.get("state")) != 0 and guard < 60:
			guard += 1
			lvl.set("beats", [])
			var d2: Node = lvl.get("dialogue")
			if d2:
				d2.set("active", false)
				d2.call("hide_all")
			if int(lvl.get("state")) == 5:
				lvl.call("_set_state", 0)
			await get_tree().process_frame
		for i in 3:
			await get_tree().process_frame

		var solved := false
		for o in lvl.get("obstacles"):
			if int(o["emotion"]) == int(c[2]):
				solved = bool(o["solved"])
		_ok("it registered as solved", solved, "")
		var after: Vector3 = target.global_position
		_ok("the object actually moved", before.distance_to(after) > 0.3,
			"moved %.2f  (%s -> %s)" % [before.distance_to(after), str(before.round()), str(after.round())])
		var col_after := _solid_at(x)
		_ok("the way is open", is_nan(col_after) or col_after < 2.2,
			"was %s, now %s" % [_s(col_before), _s(col_after)])


func _s(v: float) -> String:
	return "hole" if is_nan(v) else "%.2f" % v


func _solid_at(x: float) -> float:
	var space := lvl.get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 12, 0), Vector3(x, -6, 0))
	q.exclude = [lvl.get("p1").get_rid(), lvl.get("p2").get_rid()]
	var hit := space.intersect_ray(q)
	return NAN if hit.is_empty() else float(hit["position"].y)
