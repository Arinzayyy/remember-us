extends Node3D
## A TOTEM. She wakes it; it holds a platform out; the platform is for HIM.
##
## WHY THIS REPLACED THE BOW-BRIDGE:
## The bow used to build a walkable plank anywhere within 26 units. The throw
## carries about 18.6. So the bow out-ranged the throw by 40% AND left a
## permanent two-way walkway — which meant there was no gap in the game where
## the throw was the answer. One of the two co-op verbs was strictly dominated.
##
## THE BOW ITSELF STAYS — it is still how she reaches a totem across a gap, and
## it is still what her channelling pose is drawing. What changed is what the
## arrow DOES: she cannot make a path any more, she can only WAKE something the
## level already put there. Level design decides where crossing is possible, which is also
## far easier to build puzzles around than a free-form traversal tool.
##
## THE HOLD IS THE POINT. The platform is out only while she is channelling,
## and channelling roots her in place — she is holding a bow drawn. So she can
## never walk on her own platform. It exists for him.
##
##   his sword   plants into a wall and becomes a step ....... for HER legs
##   her totem   holds a platform out ......................... for HIS weight
##   his throw   is the only way to reach a far-side totem .... for HER
##
## Neither of them can use their own ability. That is the game.
##
## BLOCKED TOTEMS come free: the shot is a real raycast, so a rock in the way
## IS the blocker. She has to be thrown somewhere with a clean line instead.

const EXTEND_TIME := 0.28

signal woken
signal slept

var platform_span := 9.0
var platform_thickness := 0.45
## How far BELOW the post the deck is held. The deck used to hang at a fixed
## -1.1, which meant the only way to change its height was to move the totem —
## and the totem has to sit where her arrow can reach it. At the cliff those are
## two different heights: she shoots from the top, he needs the step near the
## bottom. So the deck gets its own offset.
var deck_drop := 0.0

var _post: MeshInstance3D
var _eye: MeshInstance3D
var _deck: MeshInstance3D
var _deck_body: StaticBody3D
var _shape: CollisionShape3D
var _awake := false
var _t := 0.0
var _clock := 0.0

## direction the platform extends: +1 right, -1 left
var extend_dir := 1


func setup(span: float = 9.0, dir: int = 1, drop: float = 0.0) -> void:
	platform_span = span
	extend_dir = dir
	deck_drop = drop

	# --- the totem itself: a post with an eye that opens ---
	var post_body := StaticBody3D.new()
	var pcs := CollisionShape3D.new()
	var pbox := BoxShape3D.new()
	# 1.8 TALL, NOT 3.0. A totem has to be solid or her arrow cannot find it —
	# it is a real raycast — but at 3.0 it was also a wall neither of them could
	# jump (he rises 2.24), quietly blocking the path it was placed on. At 1.8 it
	# is a step: the arrow still hits it, and a body can get over it.
	pbox.size = Vector3(0.8, 1.8, 0.8)
	pcs.shape = pbox
	post_body.add_child(pcs)
	add_child(post_body)

	_post = _mesh(Vector3(0.8, 1.8, 0.8), Vector3.ZERO, Color(0.21, 0.20, 0.19))
	_mesh(Vector3(1.05, 0.22, 1.05), Vector3(0, 0.88, 0), Color(0.27, 0.26, 0.24))
	_mesh(Vector3(1.0, 0.18, 1.0), Vector3(0, -0.82, 0), Color(0.17, 0.16, 0.15))
	_eye  = _mesh(Vector3(0.42, 0.42, 0.9), Vector3(0, 0.42, 0), Color(0.30, 0.28, 0.24))

	# --- the deck it holds out ---
	_deck_body = StaticBody3D.new()
	_shape = CollisionShape3D.new()
	var dbox := BoxShape3D.new()
	dbox.size = Vector3(platform_span, platform_thickness, 3.2)
	_shape.shape = dbox
	_shape.disabled = true
	_deck_body.add_child(_shape)
	add_child(_deck_body)

	_deck = MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(platform_span, platform_thickness, 3.2)
	_deck.mesh = dm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.46, 0.55, 0.72)
	mat.roughness = 0.8
	mat.emission_enabled = true
	mat.emission = Color(0.35, 0.55, 0.85)
	mat.emission_energy_multiplier = 0.0
	_deck.material_override = mat
	_deck_body.add_child(_deck)

	_layout(0.0)


func _mesh(size: Vector3, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mi.material_override = mat
	add_child(mi)
	return mi


func is_awake() -> bool:
	return _awake


func wake() -> void:
	if _awake:
		return
	_awake = true
	woken.emit()


func sleep() -> void:
	if not _awake:
		return
	_awake = false
	slept.emit()


func _process(delta: float) -> void:
	_clock += delta
	var target := 1.0 if _awake else 0.0
	if not is_equal_approx(_t, target):
		_t = move_toward(_t, target, delta / EXTEND_TIME)
		_layout(_t)

	# the eye: dark asleep, lit and pulsing awake
	var m: StandardMaterial3D = _eye.material_override
	if _awake:
		var pulse := 0.75 + sin(_clock * 6.0) * 0.25
		m.albedo_color = Color(0.45, 0.72, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.4, 0.7, 1.0)
		m.emission_energy_multiplier = pulse * 1.6
	else:
		m.albedo_color = Color(0.30, 0.28, 0.24)
		m.emission_energy_multiplier = 0.0


func _layout(t: float) -> void:
	# The deck slides out of the post. At t=0 it is inside the post and solid
	# collision is off, so it cannot be stood on mid-retract.
	var out := platform_span * 0.5 * t
	_deck_body.position = Vector3((0.4 + out) * extend_dir, -1.1 + deck_drop, 0)
	_deck_body.scale = Vector3(maxf(t, 0.02), 1, 1)
	_shape.disabled = t < 0.85
	var m: StandardMaterial3D = _deck.material_override
	m.emission_energy_multiplier = t * 0.5
	m.albedo_color.a = 1.0
	_deck.visible = t > 0.02
