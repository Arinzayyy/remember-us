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
const JUMP_VELOCITY_P1 := 11.0      # he  (rises 2.33)
const JUMP_VELOCITY_P2 := 13.5      # she — the higher jumper (rises 3.50)
const CARRY_OFFSET := Vector3(0, 1.9, 0)
const LAUNCH_SPEED := 22.0          # the throw: his strength + her jump
const CARRY_RANGE := 2.6
const AIR_JUMP_FACTOR := 0.8        # her mid-air correction, as a share of a normal jump
## HER BOW. It no longer builds anything — that was the bow-bridge, and it made
## the throw redundant. The bow stayed; only its job changed. She shoots a totem
## the level already placed, and holds it woken while she channels. This is the
## range of that shot, and it is a real raycast, so anything in the way blocks it.
const BOW_RANGE := 26.0
const SWORD_RANGE := 9.0   ## how far he can bury the sword into a surface

## HOW THE ADVENTURERS ARE DRAWN. Flip this and press F5.
##   "model"  — low-poly 3D characters. Modern side-scroller look.
##   "sprite" — flat pixel art standing in the 3D world. HD-2D look.
## The game was always 2.5D underneath: real physics, real camera, movement
## pinned to the X/Y plane. This constant only chooses what stands in it.
const RENDER_MODE := "model"
# ----------------------------------------------------------------------------

@export var player_index: int = 1     # 1 = he, 2 = she

var carried_by: Adventurer = null
var carrying: Adventurer = null
var current_emotion: int = -1         # Emotions enum, -1 = none
var facing: int = 1                   # 1 = right, -1 = left

## She gets ONE mid-air jump — but only after he throws her. She cannot
## double-jump on her own. It stays a thing the two of them do, not her solo move.
var air_jumps_left: int = 0

## His sword. Thrown into a wall it becomes a step; called back, it returns to
## his hand — and anything standing on it stops being held up.
var has_sword: bool = true

## SHE IS ROOTED WHILE SHE HOLDS A TOTEM WOKEN. This is the whole reason the
## totem is a co-op verb and not a switch: the platform is out only while she
## channels, and channelling means she cannot walk. So she can never cross the
## thing she is holding up. It exists for him.
var channelling: bool = false

var _prefix: String
var _sprite: Sprite3D
const CharacterRigScript := preload("res://scripts/character_rig.gd")
var _rig: Node3D
var _base_color: Color
var _frames: Dictionary = {}
var _walk_clock: float = 0.0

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

	# The collision box above never changes, whichever body goes inside it.
	# That is the entire reason this swap is cheap.
	if RENDER_MODE == "model":
		_rig = CharacterRigScript.new()
		add_child(_rig)
		_rig.setup(player_index == 1)
		return

	# HD-2D: a flat pixel sprite standing in a real 3D world.
	var who := "he" if player_index == 1 else "she"
	for f in ["idle", "walk1", "walk2", "jump"]:
		_frames[f] = load("res://art/%s_%s.png" % [who, f])

	_sprite = Sprite3D.new()
	_sprite.texture = _frames["idle"]
	_sprite.pixel_size = 1.8 / 48.0          # 48px tall art == 1.8 world units
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.position.y = 0.03
	add_child(_sprite)


func _face_nub() -> void:
	if _sprite:
		_sprite.flip_h = facing < 0
	if _rig:
		_rig.set_facing(facing)


func _physics_process(delta: float) -> void:
	_read_emotion()

	if carried_by != null:
		global_position = carried_by.global_position + CARRY_OFFSET
		velocity = Vector3.ZERO
		_animate(delta)          # she still has to look like a person up there
		return

	var dir := 0.0
	if not channelling:
		if Input.is_action_pressed(_prefix + "left"):
			dir -= 1.0
		if Input.is_action_pressed(_prefix + "right"):
			dir += 1.0

	# is_on_floor() is stale while she's being carried (move_and_slide never runs),
	# so it still reads TRUE on the first frame after a throw. Requiring a
	# non-upward velocity means "flying upwards" can never be mistaken for
	# "standing on the ground" — which would otherwise eat her air jump instantly.
	var grounded := is_on_floor() and velocity.y <= 0.0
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
		if Input.is_action_just_pressed(_prefix + "jump") and not channelling:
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

	_animate(delta)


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


## What the body is doing right now, in one word. Both renderers read this.
func _state() -> String:
	if carried_by != null:
		return "carried"
	if carrying != null:
		return "carry"
	if channelling:
		return "carry"          # braced, arms up — reads as drawing the bow
	if not is_on_floor():
		return "rise" if velocity.y > 0.0 else "fall"
	if absf(velocity.x) > 0.4:
		return "walk"
	return "idle"


func _animate(delta: float) -> void:
	var emo_amount := 0.0
	var emo_col := Color(1, 1, 1)
	if current_emotion != -1:
		emo_col = Emotions.color(current_emotion)
		emo_amount = 0.45

	if _rig != null:
		_rig.pose(_state(), clampf(absf(velocity.x) / SPEED, 0.0, 1.0), delta)
		_rig.set_emotion_tint(emo_col, emo_amount)
		return

	_tint()


## Pick the frame, and colour it by whatever they're feeling.
func _tint() -> void:
	if _sprite == null:
		return

	var frame := "idle"
	if not is_on_floor():
		frame = "jump"
	elif absf(velocity.x) > 0.4:
		_walk_clock += 0.016 * maxf(1.0, absf(velocity.x) / 3.0)
		frame = "walk1" if fmod(_walk_clock, 0.36) < 0.18 else "walk2"
	_sprite.texture = _frames[frame]

	# The player sees their OWN feeling. They still have to say it out loud.
	if current_emotion == -1:
		_sprite.modulate = Color(1, 1, 1)
	else:
		_sprite.modulate = Color(1, 1, 1).lerp(Emotions.color(current_emotion), 0.45)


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
