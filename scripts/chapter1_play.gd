extends Node3D
## Attached to the baked scenes/chapter1.tscn so you can WALK AROUND the set.
## It only spawns the two adventurers and follows them — it builds nothing, so
## every prop stays editable in the editor. Detach it and the scene is a pure
## environment you can dress in peace.

var p1: Adventurer
var p2: Adventurer
var cam: Camera3D

func _ready() -> void:
	cam = get_node_or_null("Camera3D")
	p1 = _spawn(1, Vector3(4, 2, 0))
	p2 = _spawn(2, Vector3(7, 2, 0))

func _spawn(i: int, pos: Vector3) -> Adventurer:
	var a := Adventurer.new()
	a.player_index = i
	a.position = pos
	add_child(a)
	return a

func _process(delta: float) -> void:
	if cam == null or p1 == null or p2 == null:
		return
	var mid := (p1.global_position + p2.global_position) * 0.5
	var spread := absf(p1.global_position.x - p2.global_position.x)
	var target := Vector3(mid.x, maxf(mid.y, 1.0) + 1.6, 8.0 + spread * 0.55)
	cam.position = cam.position.lerp(target, clampf(delta * 4.0, 0, 1))
