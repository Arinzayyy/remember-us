class_name CharacterRig
extends Node3D
## A low-poly 3D adventurer, built entirely in code.
##
## WHY THIS EXISTS: the game was ALREADY 2.5D — CharacterBody3D, real physics,
## a perspective camera, a 3D world, movement pinned to the X/Y plane. The only
## thing that was 2D was the flat sprite standing in it. This swaps that sprite
## for an actual model. Nothing else in the game changes.
##
## This is a BLOCKOUT rig — programmer art in three dimensions. It exists so you
## can see the game in 3D today and judge the direction before anyone spends a
## dollar. A real .glb (Blender / Meshy / Quaternius / an artist) drops into
## _build() and the animation below is thrown away in favour of its AnimationPlayer.
##
## Everything is procedural: no skeleton, no imported animation. Limbs are nested
## Node3Ds and the walk cycle is trigonometry. That's why it costs nothing and
## why it will never look better than "decent stylised blockout".

# ------------------------------------------------------------------ PALETTE --
const SKIN_HE   := Color(0.478, 0.290, 0.180)
const SKIN_SHE  := Color(0.408, 0.239, 0.149)
const HAIR      := Color(0.110, 0.078, 0.071)
const CLOAK     := Color(0.180, 0.322, 0.212)   # the shared green
const CLOAK_LO  := Color(0.125, 0.227, 0.153)
const TUNIC     := Color(0.149, 0.157, 0.180)
const LEATHER   := Color(0.361, 0.243, 0.149)
const GOLD      := Color(0.776, 0.627, 0.243)
const STEEL     := Color(0.690, 0.714, 0.753)
const WOOD      := Color(0.471, 0.329, 0.180)
const EYE       := Color(0.930, 0.930, 0.940)

## Characters are never in flat profile — they turn slightly toward the camera.
## This one value is most of what separates "2.5D platformer" from "paper doll".
const TURN_TOWARD_CAMERA := 26.0
const TURN_SPEED := 12.0

var _hips: Node3D
var _chest: Node3D
var _head: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _cloak: Node3D

var _mats: Array[Dictionary] = []   # {mat, base} — for emotion tinting
var _clock := 0.0
var _target_yaw := 0.0
var _yaw := 0.0
var _hip_home := 0.0


func setup(is_he: bool) -> void:
	_build(is_he)
	_target_yaw = deg_to_rad(90.0 - TURN_TOWARD_CAMERA)
	_yaw = _target_yaw


# ================================================================== BUILDING ==
func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.86
	m.metallic_specular = 0.35
	# A touch of rim light stops low-poly shapes from reading as flat cardboard
	# once they're lit from one side.
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.4
	_mats.append({"mat": m, "base": col})
	return m


func _piece(parent: Node3D, mesh: Mesh, pos: Vector3, col: Color,
		rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	mi.material_override = _mat(col)
	parent.add_child(mi)
	return mi


func _box(sx: float, sy: float, sz: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(sx, sy, sz)
	return b


func _cap(radius: float, height: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = height
	c.radial_segments = 6      # faceted on purpose — the low-poly read
	c.rings = 2
	return c


func _ball(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 9
	s.rings = 5
	return s


func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## Builds facing +X. The whole rig is yawed at runtime, so the sword really is
## on his right hip from both sides — something a flipped sprite can never do.
func _build(is_he: bool) -> void:
	var skin := SKIN_HE if is_he else SKIN_SHE
	var shoulder_w := 0.30 if is_he else 0.245
	var chest_d := 0.24 if is_he else 0.21

	# The player's collision box is 1.8 tall centred on the origin, so the feet
	# are at -0.9. Everything below is measured up from the soles.
	var root := Node3D.new()
	root.position = Vector3(0, -0.9, 0)
	add_child(root)

	_hips = _joint(root, Vector3(0, 0.86, 0))
	_hip_home = 0.86
	_piece(_hips, _box(0.30, 0.18, chest_d), Vector3(0, 0.04, 0), TUNIC)
	_piece(_hips, _box(0.33, 0.07, chest_d + 0.02), Vector3(0, 0.02, 0), LEATHER)   # belt
	_piece(_hips, _box(0.05, 0.05, 0.02), Vector3(0, 0.02, chest_d * 0.5), GOLD)    # buckle

	# ---- legs -------------------------------------------------------------
	for side in [-1, 1]:
		var hip := _joint(_hips, Vector3(0, -0.02, 0.105 * side))
		_piece(hip, _cap(0.072, 0.34), Vector3(0, -0.19, 0), TUNIC)
		var knee := _joint(hip, Vector3(0, -0.38, 0))
		_piece(knee, _cap(0.062, 0.30), Vector3(0, -0.17, 0), TUNIC)
		_piece(knee, _box(0.17, 0.09, 0.13), Vector3(0.03, -0.35, 0), LEATHER)  # boot
		if side < 0:
			_leg_l = hip; _knee_l = knee
		else:
			_leg_r = hip; _knee_r = knee

	# ---- chest ------------------------------------------------------------
	_chest = _joint(_hips, Vector3(0, 0.14, 0))
	_piece(_chest, _box(0.26, 0.42, shoulder_w * 2.0 - 0.08), Vector3(0, 0.20, 0), TUNIC)
	# shoulder mantle — the shared cloak, the thing that dresses them as a unit
	_piece(_chest, _box(0.30, 0.13, shoulder_w * 2.0 + 0.05), Vector3(-0.01, 0.38, 0), CLOAK)
	_piece(_chest, _ball(0.035), Vector3(0.13, 0.36, 0), GOLD)                      # the clasp
	# the cloak itself, hanging off the back (-X is behind when facing +X)
	_cloak = _joint(_chest, Vector3(-0.11, 0.36, 0))
	_piece(_cloak, _box(0.05, 0.62, shoulder_w * 2.0 - 0.02), Vector3(0, -0.30, 0), CLOAK_LO,
		Vector3(0, 0, -3))

	# ---- arms -------------------------------------------------------------
	for side in [-1, 1]:
		var sh := _joint(_chest, Vector3(0, 0.36, (shoulder_w + 0.02) * side))
		_piece(sh, _cap(0.055, 0.26), Vector3(0, -0.14, 0), TUNIC)
		var el := _joint(sh, Vector3(0, -0.28, 0))
		_piece(el, _cap(0.05, 0.24), Vector3(0, -0.13, 0), skin)
		_piece(el, _box(0.09, 0.10, 0.09), Vector3(0.01, -0.27, 0), skin)           # hand
		_piece(el, _box(0.105, 0.09, 0.105), Vector3(0, -0.08, 0), LEATHER)         # wrap
		if side < 0:
			_arm_l = sh; _elbow_l = el
		else:
			_arm_r = sh; _elbow_r = el

	# ---- head -------------------------------------------------------------
	_head = _joint(_chest, Vector3(0, 0.50, 0))
	_piece(_head, _cap(0.055, 0.10), Vector3(0, 0.02, 0), skin)                     # neck
	_piece(_head, _ball(0.155), Vector3(0.005, 0.16, 0), skin, Vector3.ZERO,
		Vector3(1.0, 1.08, 0.95))
	# eyes, set forward on the +X face
	_piece(_head, _ball(0.024), Vector3(0.125, 0.185, 0.062), EYE)
	_piece(_head, _ball(0.024), Vector3(0.125, 0.185, -0.062), EYE)

	if is_he:
		# locs — a cap plus a fall of strands to the shoulder
		_piece(_head, _ball(0.165), Vector3(-0.012, 0.20, 0), HAIR, Vector3.ZERO,
			Vector3(1.0, 0.92, 1.02))
		for i in range(7):
			var a := -0.9 + i * 0.30
			_piece(_head, _cap(0.026, 0.24),
				Vector3(-0.10 - cos(a) * 0.03, 0.07, sin(a) * 0.15), HAIR,
				Vector3(0, 0, 6))
		# short beard
		_piece(_head, _box(0.10, 0.11, 0.20), Vector3(0.10, 0.075, 0), HAIR)
		# sword, sheathed on the hip, drawn into the right hand when he swings
		var scab := _joint(_hips, Vector3(-0.06, -0.02, 0.17))
		scab.rotation_degrees = Vector3(0, 0, 18)
		_piece(scab, _box(0.055, 0.52, 0.10), Vector3(0, -0.24, 0), LEATHER)
		_piece(scab, _box(0.07, 0.05, 0.20), Vector3(0, 0.03, 0), GOLD)
		_piece(scab, _cap(0.028, 0.16), Vector3(0, 0.13, 0), LEATHER)
	else:
		# high afro puff
		_piece(_head, _ball(0.135), Vector3(-0.02, 0.245, 0), HAIR, Vector3.ZERO,
			Vector3(1.0, 0.95, 1.0))
		_piece(_head, _ball(0.16), Vector3(-0.01, 0.35, 0), HAIR, Vector3.ZERO,
			Vector3(0.95, 0.88, 0.95))
		# two braids framing the face, gold beads at the ends
		for side2 in [-1, 1]:
			_piece(_head, _cap(0.024, 0.30), Vector3(0.045, 0.09, 0.115 * side2), HAIR)
			_piece(_head, _ball(0.031), Vector3(0.045, -0.06, 0.115 * side2), GOLD)
		_piece(_head, _ball(0.028), Vector3(0.02, 0.13, 0.155), GOLD)               # hoop
		# bow across her back — an arc of segments plus the string
		var bow := _joint(_chest, Vector3(-0.17, 0.24, 0))
		bow.rotation_degrees = Vector3(14, 0, 0)
		for i in range(9):
			var t := (float(i) / 8.0) * 2.0 - 1.0
			_piece(bow, _cap(0.022, 0.13),
				Vector3(-0.06 * (1.0 - t * t), t * 0.31, 0), WOOD,
				Vector3(0, 0, t * 26.0))
		_piece(bow, _cap(0.007, 0.62), Vector3(0.0, 0, 0), Color(0.80, 0.80, 0.76))


# ================================================================= ANIMATION ==
func set_facing(f: int) -> void:
	# Never square-on to the camera, never flat profile — always the 3/4 turn.
	_target_yaw = deg_to_rad(90.0 - TURN_TOWARD_CAMERA) if f > 0 \
		else deg_to_rad(-90.0 + TURN_TOWARD_CAMERA)


## state: "idle" | "walk" | "rise" | "fall" | "carry" | "carried"
func pose(state: String, speed_ratio: float, delta: float) -> void:
	_yaw = lerp_angle(_yaw, _target_yaw, minf(1.0, TURN_SPEED * delta))
	rotation.y = _yaw

	match state:
		"walk":  _pose_walk(speed_ratio, delta)
		"rise":  _pose_air(true, delta)
		"fall":  _pose_air(false, delta)
		"carry": _pose_carry(delta)
		"carried": _pose_carried(delta)
		_:       _pose_idle(delta)


func _ease(node: Node3D, target: Vector3, delta: float, rate: float = 14.0) -> void:
	var t := minf(1.0, rate * delta)
	node.rotation.x = lerp_angle(node.rotation.x, target.x, t)
	node.rotation.y = lerp_angle(node.rotation.y, target.y, t)
	node.rotation.z = lerp_angle(node.rotation.z, target.z, t)


func _pose_idle(delta: float) -> void:
	_clock += delta * 1.7
	var b := sin(_clock)
	_hips.position.y = _hip_home + b * 0.009
	_ease(_hips,  Vector3.ZERO, delta, 8.0)
	_ease(_chest, Vector3(0, 0, -0.03 + b * 0.02), delta, 8.0)
	_ease(_head,  Vector3(0, sin(_clock * 0.42) * 0.10, b * 0.02), delta, 6.0)
	_ease(_leg_l, Vector3.ZERO, delta, 10.0)
	_ease(_leg_r, Vector3.ZERO, delta, 10.0)
	_ease(_knee_l, Vector3.ZERO, delta, 10.0)
	_ease(_knee_r, Vector3.ZERO, delta, 10.0)
	# arms hang, with a little life in them
	_ease(_arm_l, Vector3(0, 0, -0.10 + b * 0.035), delta, 8.0)
	_ease(_arm_r, Vector3(0, 0,  0.10 - b * 0.035), delta, 8.0)
	_ease(_elbow_l, Vector3(0, 0, -0.14), delta, 8.0)
	_ease(_elbow_r, Vector3(0, 0,  0.14), delta, 8.0)
	_ease(_cloak, Vector3(0, 0, -0.05 + b * 0.03), delta, 5.0)


func _pose_walk(speed_ratio: float, delta: float) -> void:
	_clock += delta * (5.5 + speed_ratio * 4.5)
	var s := sin(_clock)
	var c := cos(_clock)
	var amp: float = 0.30 + speed_ratio * 0.42

	# Hips bob twice per stride and dip on the plant — that double-bounce is
	# what makes a walk read as weight rather than a slide.
	_hips.position.y = _hip_home + absf(s) * 0.045 - 0.022
	_ease(_hips,  Vector3(0, 0, 0), delta, 12.0)
	_ease(_chest, Vector3(0, -c * 0.10, -0.06 - speed_ratio * 0.06), delta, 12.0)
	_ease(_head,  Vector3(0, c * 0.06, 0.03), delta, 10.0)

	# legs swing opposite; the trailing knee folds so the foot clears the floor
	_ease(_leg_l, Vector3(0, 0,  s * amp), delta, 18.0)
	_ease(_leg_r, Vector3(0, 0, -s * amp), delta, 18.0)
	_ease(_knee_l, Vector3(0, 0, -maxf(0.0, -s) * (0.55 + speed_ratio * 0.5)), delta, 18.0)
	_ease(_knee_r, Vector3(0, 0, -maxf(0.0,  s) * (0.55 + speed_ratio * 0.5)), delta, 18.0)

	# arms counter-swing
	_ease(_arm_l, Vector3(0, 0, -s * amp * 0.75), delta, 15.0)
	_ease(_arm_r, Vector3(0, 0,  s * amp * 0.75), delta, 15.0)
	_ease(_elbow_l, Vector3(0, 0, -0.30 - maxf(0.0, -s) * 0.3), delta, 12.0)
	_ease(_elbow_r, Vector3(0, 0, -0.30 - maxf(0.0,  s) * 0.3), delta, 12.0)
	# the cloak trails behind the run
	_ease(_cloak, Vector3(0, 0, -0.18 - speed_ratio * 0.35 + s * 0.05), delta, 7.0)


func _pose_air(rising: bool, delta: float) -> void:
	_hips.position.y = lerpf(_hips.position.y, _hip_home, minf(1.0, 10.0 * delta))
	if rising:
		_ease(_hips,  Vector3.ZERO, delta)
		_ease(_chest, Vector3(0, 0, -0.14), delta)
		_ease(_leg_l, Vector3(0, 0,  0.55), delta)
		_ease(_leg_r, Vector3(0, 0, -0.22), delta)
		_ease(_knee_l, Vector3(0, 0, -1.10), delta)
		_ease(_knee_r, Vector3(0, 0, -0.30), delta)
		_ease(_arm_l, Vector3(0, 0, -2.30), delta)
		_ease(_arm_r, Vector3(0, 0, -2.05), delta)
	else:
		_ease(_chest, Vector3(0, 0, 0.10), delta)
		_ease(_leg_l, Vector3(0, 0,  0.34), delta)
		_ease(_leg_r, Vector3(0, 0, -0.46), delta)
		_ease(_knee_l, Vector3(0, 0, -0.45), delta)
		_ease(_knee_r, Vector3(0, 0, -0.18), delta)
		_ease(_arm_l, Vector3(0, 0, -1.55), delta)
		_ease(_arm_r, Vector3(0, 0, -1.25), delta)
	_ease(_elbow_l, Vector3(0, 0, -0.45), delta)
	_ease(_elbow_r, Vector3(0, 0, -0.45), delta)
	_ease(_head, Vector3.ZERO, delta, 8.0)
	_ease(_cloak, Vector3(0, 0, -0.55), delta, 6.0)


func _pose_carry(delta: float) -> void:
	# He's holding her overhead. Braced, knees soft, arms up.
	_clock += delta * 2.2
	_hips.position.y = _hip_home - 0.045 + sin(_clock) * 0.006
	_ease(_chest, Vector3(0, 0, 0.05), delta, 10.0)
	_ease(_leg_l, Vector3(0, 0,  0.16), delta, 10.0)
	_ease(_leg_r, Vector3(0, 0, -0.16), delta, 10.0)
	_ease(_knee_l, Vector3(0, 0, -0.30), delta, 10.0)
	_ease(_knee_r, Vector3(0, 0, -0.30), delta, 10.0)
	_ease(_arm_l, Vector3(0, 0, -2.75), delta, 10.0)
	_ease(_arm_r, Vector3(0, 0, -2.75), delta, 10.0)
	_ease(_elbow_l, Vector3(0, 0, 0.35), delta, 10.0)
	_ease(_elbow_r, Vector3(0, 0, 0.35), delta, 10.0)
	_ease(_head, Vector3(0, 0, -0.10), delta, 8.0)


func _pose_carried(delta: float) -> void:
	# She's up there. Balanced, arms out, not enjoying it.
	_clock += delta * 3.0
	_hips.position.y = _hip_home
	_ease(_chest, Vector3(0, 0, sin(_clock) * 0.05), delta, 8.0)
	_ease(_leg_l, Vector3(0, 0,  0.30), delta, 10.0)
	_ease(_leg_r, Vector3(0, 0,  0.30), delta, 10.0)
	_ease(_knee_l, Vector3(0, 0, -0.55), delta, 10.0)
	_ease(_knee_r, Vector3(0, 0, -0.55), delta, 10.0)
	_ease(_arm_l, Vector3(0, 0, -1.45 + sin(_clock) * 0.10), delta, 10.0)
	_ease(_arm_r, Vector3(0, 0, -1.45 - sin(_clock) * 0.10), delta, 10.0)
	_ease(_elbow_l, Vector3(0, 0, -0.25), delta, 10.0)
	_ease(_elbow_r, Vector3(0, 0, -0.25), delta, 10.0)


# =================================================================== TINTING ==
## Emotion still reads on the body — but now it's a wash over real materials
## instead of a flat sprite modulate.
func set_emotion_tint(col: Color, amount: float) -> void:
	for entry in _mats:
		var m: StandardMaterial3D = entry["mat"]
		var base: Color = entry["base"]
		m.albedo_color = base.lerp(col, amount)
		m.emission_enabled = amount > 0.01
		if amount > 0.01:
			m.emission = col
			m.emission_energy_multiplier = amount * 0.55
