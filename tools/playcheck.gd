extends Node
## VISUAL PASS — a frame at every beat, at gameplay scale, with the real camera.
##
## The camera is not mine to drive: the level's own follow-cam lerps toward the
## pair every frame, so setting it by hand and then capturing gives a frame that
## never happens in play. Instead this puts the BODIES where the beat happens
## and drives the level's own _update_camera once with delta 1.0 — it is a lerp
## with a clamped weight, so that snaps it exactly to the target it was heading
## for. Real framing, two frames per stop.

var lvl: Node
var _f := 0
var _i := 0
var _busy := false

## name, HIS position, HERS. Some beats are hers alone; the camera frames what
## it would actually frame at that moment.
@export var only_from := 0
var stops := [
	["01_wake",     Vector3(7.4, 0.9, 0),    Vector3(10.6, 0.9, 0)],
	["02_fire",     Vector3(18.4, 0.9, 0),   Vector3(21.6, 0.9, 0)],
	["03_cups",     Vector3(22.6, 0.9, 0),   Vector3(25.8, 0.9, 0)],
	["04_well",     Vector3(31.8, 0.9, 0),   Vector3(36.2, 0.9, 0)],
	["05_slab",     Vector3(40.6, 0.9, 0),   Vector3(42.4, 0.9, 0)],
	["06_foliage",  Vector3(49.6, 0.9, 0),   Vector3(51.4, 0.9, 0)],
	["07_cliff",    Vector3(56.4, 0.9, 0),   Vector3(59.0, 0.9, 0)],
	["08_boots",    Vector3(58.0, 0.9, 0),   Vector3(63.5, 4.9, 0)],
	["09_tally",    Vector3(74.0, 4.9, 0),   Vector3(77.0, 4.9, 0)],
	["10_shelf",    Vector3(78.4, 4.9, 0),   Vector3(81.0, 9.0, 0)],
	["11_bedrolls", Vector3(84.6, 4.9, 0),   Vector3(88.0, 4.9, 0)],
	["12_chasm",    Vector3(90.6, 4.9, 0),   Vector3(113.8, 4.9, 0)],
	["13_gate",     Vector3(124.4, 4.9, 0),  Vector3(126.6, 4.9, 0)],
]

## Beats that want a deck standing: stop name -> which totem to wake.
const WAKE_AT := {"08_boots": "step_totem", "12_chasm": "bridge_totem"}


func _ready() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	lvl = ps.instantiate()
	add_child(lvl)


func _process(_d: float) -> void:
	if _busy:
		return
	_f += 1
	if _f < 6:
		return
	if _f == 6:
		_i = int(OS.get_environment("SHOT_FROM")) if OS.has_environment("SHOT_FROM") else 0
		# Clear the opening so a dialogue panel is not printed over every frame.
		var dlg: Node = lvl.get("dialogue")
		if dlg:
			dlg.set("active", false)
			dlg.call("hide_all")
		var tut: Node = lvl.get("tutorial")
		if tut:
			tut.set("active", false)
			tut.call("_hide_ui")
		lvl.call("_set_state", 0)          # State.PLAYING
		# every beat has already been said; we are here to look at the level
		for b in lvl.get("beats"):
			b["fired"] = true
		return

	var stop_at: int = int(OS.get_environment("SHOT_TO")) if OS.has_environment("SHOT_TO") else stops.size()
	if _i >= mini(stop_at, stops.size()):
		get_tree().quit()
		return

	var s: Array = stops[_i]
	var p1: Node3D = lvl.get("p1")
	var p2: Node3D = lvl.get("p2")
	p1.global_position = s[1]
	p2.global_position = s[2]
	p1.velocity = Vector3.ZERO
	p2.velocity = Vector3.ZERO
	p1.set_physics_process(false)
	p2.set_physics_process(false)

	for k in WAKE_AT:
		var t: Node3D = lvl.get(WAKE_AT[k])
		if t:
			t.call("wake" if k == str(s[0]) else "sleep")

	lvl.call("_update_camera", 1.0)
	_i += 1

	_busy = true
	for i in 3:                      # the deck slides out in well under one frame here
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://art/beat_%s.png" % s[0])
	print("shot ", s[0], "  cam=", (lvl.get("camera") as Camera3D).position)
	_busy = false
