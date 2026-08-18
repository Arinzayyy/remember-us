class_name Adventurer
extends CharacterBody3D
## One of the two adventurers. Movement is locked to the X/Y plane (Z is pinned)
## so this is already the HD-2D architecture — swap the box for a sprite later
## and nothing here changes.

# ---------------------------------------------------------------- TUNING ----
# These are the numbers to fiddle with during playtesting. Change them, press
# F5, feel the difference. This is the whole point of M1.
const SPEED := 7.0
const ACCEL := 60.0
const FRICTION := 50.0
const AIR_ACCEL := 22.0   ## steering in mid-air — weaker than on the ground
const AIR_DRAG := 1.5     ## almost none: ground friction in the air would eat a throw whole
const GRAVITY := 26.0
const JUMP_VELOCITY_P1 := 10.0      # he
const JUMP_VELOCITY_P2 := 13.5      # she — the higher jumper
const CARRY_OFFSET := Vector3(0, 1.9, 0)
const LAUNCH_SPEED := 22.0          # the throw: his strength + her jump
const CARRY_RANGE := 2.6
const AIR_JUMP_FACTOR := 0.8        # her mid-air correction, as a share of a normal jump
const BOW_RANGE := 26.0
# ----------------------------------------------------------------------------

@export var player_index: int = 1     # 1 = he, 2 = she

var carried_by: Adventurer = null
var carrying: Adventurer = null
var current_emotion: int = -1         # Emotions enum, -1 = none
var facing: int = 1                   # 1 = right, -1 = left

## She gets ONE mid-air jump — but only after he throws her. She cannot
## double-jump on her own. It stays a thing the two of them do, not her solo move.
var air_jumps_left: int = 0

var _prefix: String
var _mesh: MeshInstance3D
var _nub: MeshInstance3D
var _base_color: Color

signal emotion_changed(index: int, emotion: int)
signal air_jumped


func _ready() -> void:
	_prefix = "p%d_" % player_index
	_base_color = Color(0.29, 0.47, 0.75) if player_index == 1 else Color(0.75, 0.40, 0.52)
	_build_body()


func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.8, 0.9)
	shape.shape = box
	add_child(shape)

	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 1.8, 0.9)
	_mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _base_color
	_mesh.material_override = mat
	add_child(_mesh)

	# A small nub so you can tell which way a featureless box is facing.
	_nub = MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(0.3, 0.3, 0.3)
	_nub.mesh = nm
	_nub.position = Vector3(0.5, 0.45, 0)
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color(1, 1, 1)
	_nub.material_override = nmat
	add_child(_nub)


func _face_nub() -> void:
	if _nub:
		_nub.position.x = 0.5 * facing


func _physics_process(delta: float) -> void:
	_read_emotion()

	if carried_by != null:
		global_position = carried_by.global_position + CARRY_OFFSET
		velocity = Vector3.ZERO
		return

	var dir := 0.0
	if Input.is_action_pressed(_prefix + "left"):
		dir -= 1.0
	if Input.is_action_pressed(_prefix + "right"):
		dir += 1.0

	var grounded := is_on_floor()
	if dir != 0.0:
		facing = int(sign(dir))
		_face_nub()
		# Steering must never brake a throw that's already faster than a run —
		# unless she's deliberately pushing back against it.
		var flying_fast := not grounded and absf(velocity.x) > SPEED and signf(dir) == signf(velocity.x)
		if not flying_fast:
			velocity.x = move_toward(velocity.x, dir * SPEED, (ACCEL if grounded else AIR_ACCEL) * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, (FRICTION if grounded else AIR_DRAG) * delta)

	if grounded:
		air_jumps_left = 0
		if Input.is_action_just_pressed(_prefix + "jump"):
			velocity.y = JUMP_VELOCITY_P1 if player_index == 1 else JUMP_VELOCITY_P2
	else:
		velocity.y -= GRAVITY * delta
		# Mid-air correction — only available because he threw her.
		if air_jumps_left > 0 and Input.is_action_just_pressed(_prefix + "jump"):
			air_jumps_left -= 1
			velocity.y = JUMP_VELOCITY_P2 * AIR_JUMP_FACTOR
			air_jumped.emit()

	# Carrying changes his handling — deliberately. She is not weightless.
	if carrying != null:
		velocity.x *= 0.82

	move_and_slide()

	# Pin to the 2D plane.
	global_position.z = 0.0
	velocity.z = 0.0

	_tint()


## Hold an emotion button to channel it. Release to stop.
## Nothing about your choice is shown to your partner — that is the design.
func _read_emotion() -> void:
	var prev := current_emotion
	var e := -1
	if Input.is_action_pressed(_prefix + "anger"):
		e = Emotions.ANGER
	elif Input.is_action_pressed(_prefix + "sadness"):
		e = Emotions.SADNESS
	elif Input.is_action_pressed(_prefix + "love"):
		e = Emotions.LOVE
	current_emotion = e
	if e != prev:
		emotion_changed.emit(player_index, e)


func _tint() -> void:
	var mat: StandardMaterial3D = _mesh.material_override
	if current_emotion == -1:
		mat.albedo_color = _base_color
		mat.emission_enabled = false
	else:
		# The player sees their OWN feeling. They still have to say it out loud.
		mat.albedo_color = _base_color.lerp(Emotions.color(current_emotion), 0.55)
		mat.emission_enabled = true
		mat.emission = Emotions.color(current_emotion)
		mat.emission_energy_multiplier = 0.6


func try_carry(other: Adventurer) -> bool:
	if carrying != null or carried_by != null:
		return false
	if global_position.distance_to(other.global_position) > CARRY_RANGE:
		return false
	carrying = other
	other.carried_by = self
	return true


## Throw her along a chosen arc. She gets one mid-air jump out of it.
func launch_carried(angle_rad: float) -> void:
	if carrying == null:
		return
	var other: Adventurer = carrying
	other.carried_by = null
	other.global_position = global_position + CARRY_OFFSET
	other.velocity = Vector3(cos(angle_rad) * LAUNCH_SPEED * facing,
		sin(angle_rad) * LAUNCH_SPEED, 0)
	other.air_jumps_left = 1
	other.facing = facing
	other._face_nub()
	carrying = null


## She climbs down herself. She is never stuck up there.
func drop_carried() -> void:
	if carrying == null:
		return
	var other: Adventurer = carrying
	other.carried_by = null
	other.global_position = global_position + CARRY_OFFSET
	other.velocity = Vector3(velocity.x, 2.0, 0)
	carrying = null
