extends Node
## Proof frames for the speech bubbles. Plays a real beat at a real place and
## captures it mid-sentence, so what you are looking at is the game talking and
## not a mock-up of the game talking.

var lvl: Node
var _f := 0
var _i := 0
var _busy := false

## name, beat index, line index, HIS spot, HERS
var shots := [
	["bub_her",  1, 0,  Vector3(18.4, 0.9, 0), Vector3(21.6, 0.9, 0)],
	["bub_him",  1, 1,  Vector3(18.4, 0.9, 0), Vector3(21.6, 0.9, 0)],
	["bub_long", 1, 4,  Vector3(18.4, 0.9, 0), Vector3(21.6, 0.9, 0)],
	["bub_solo", 3, 2,  Vector3(58.0, 0.9, 0), Vector3(63.5, 4.9, 0)],
	["bub_walk_a", 1, 8, Vector3(16.0, 0.9, 0), Vector3(19.5, 0.9, 0)],
	["bub_walk_b", 1, 8, Vector3(23.5, 0.9, 0), Vector3(26.5, 0.9, 0)],
]

func _ready() -> void:
	lvl = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(lvl)


func _process(_d: float) -> void:
	if _busy:
		return
	_f += 1
	if _f < 6:
		return
	if _f == 6:
		# DIAGNOSTIC: kill depth of field for this run only.
		if OS.has_environment("NO_DOF"):
			var cam: Camera3D = lvl.get("camera")
			var at := cam.attributes as CameraAttributesPractical
			if at: at.dof_blur_far_enabled = false
		var tut: Node = lvl.get("tutorial")
		if tut:
			tut.set("active", false)
			tut.call("_hide_ui")
		return

	if _i >= shots.size():
		get_tree().quit()
		return

	var s: Array = shots[_i]
	var p1: Node3D = lvl.get("p1")
	var p2: Node3D = lvl.get("p2")
	p1.global_position = s[3]
	p2.global_position = s[4]
	p1.velocity = Vector3.ZERO
	p2.velocity = Vector3.ZERO
	p1.set_physics_process(false)
	p2.set_physics_process(false)
	lvl.call("_update_camera", 1.0)

	var beat: Dictionary = lvl.get("beats")[int(s[1])]
	var all: Array = beat["lines"]
	var dlg: Node = lvl.get("dialogue")
	dlg.call("hide_all")
	# slice from the line we want, so it is line 0 of what plays
	dlg.call("play", all.slice(int(s[2])), str(beat["id"]))
	lvl.call("_set_state", 5)             # State.TALKING
	_i += 1

	_busy = true
	# let it type for a few frames, then finish the line so the shot is not a
	# half-word — the typewriter is real, the screenshot just shouldn't wobble
	for i in 3:
		await get_tree().process_frame
	dlg.set("shown", 9999.0)
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://art/%s%s.png" % [s[0], ("_nodof" if OS.has_environment("NO_DOF") else "")])
	print("shot ", s[0])
	_busy = false
