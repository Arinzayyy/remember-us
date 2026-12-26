extends Node
## Capture a run of frames from one camera so the fire's animation can be seen
## as an animation, not asserted in a sentence.

const FRAMES := 26
const EVERY := 3          # engine frames between captures

var _cam: Camera3D
var _n := 0
var _f := 0

func _ready() -> void:
	var lvl: Node = (load("res://scenes/chapter1.tscn") as PackedScene).instantiate()
	lvl.set_script(null)
	add_child(lvl)
	_cam = lvl.get_node("Camera3D")
	_cam.position = Vector3(20.6, 1.35, 4.2)
	_cam.rotation_degrees = Vector3(-9, 4, 0)
	_cam.fov = 38.0

func _process(_d: float) -> void:
	_f += 1
	if _f % EVERY != 0:
		return
	if _n >= FRAMES:
		get_tree().quit()
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://art/flame/f%02d.png" % _n)
	print("frame ", _n)
	_n += 1
