extends Node

var shots := [
	["wide",   Vector3(20, 3.2, 11.0),  Vector3(-6, 0, 0),  52.0],
	["sky",    Vector3(30, 4.0, 6.0),   Vector3(24, 20, 0), 60.0],
]
var _i := 0
var _cam: Camera3D
var _f := 0

func _ready() -> void:
	var ps: PackedScene = load("res://scenes/chapter1.tscn")
	var lvl: Node = ps.instantiate()
	if lvl.has_method("set_script"):
		lvl.set_script(null)          # do not spawn players for a still
	add_child(lvl)
	_cam = lvl.get_node("Camera3D")

func _process(_d: float) -> void:
	_f += 1
	if _f < 12:
		return
	_f = 0
	if _i >= shots.size():
		get_tree().quit()
		return
	var s: Array = shots[_i]
	_cam.position = s[1]
	_cam.rotation_degrees = s[2]
	_cam.fov = s[3]
	_i += 1
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://art/shot_%s.png" % s[0])
	print("shot ", s[0])
