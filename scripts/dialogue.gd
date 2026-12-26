class_name Dialogue
extends Node
## The dialogue system.
##
## Lines are tagged by ROLE, never by character:
##   KNIGHT  — the Performative Knight
##   PURIST  — the Emotional Purist
##   WORLD   — narration, signage, whatever the world itself says
##
## Which body those roles are wearing was decided by the couple's own answers
## in the questionnaire. Write the script once; it casts itself. This is the
## whole reason the casting engine exists.
##
## Tokens available in any line:
##   {dog}   the name the couple invented for "a good name for a dog"
##   {them}  the OTHER character's role-appropriate address — always "babe"
##
##
## SPEECH BUBBLES, not a box at the bottom.
##
## A panel across the bottom of the screen is the cheapest way to show dialogue
## and the worst way to show THIS dialogue: this is a two-hander where half the
## joke is which of them said the thing. A box has to tell you with a name
## label. A bubble tells you by being over their head — faster, funnier, and it
## survives being read out of the corner of your eye while you are also trying
## to jump.
##
## Every line also carries a stable ID, because these are meant to be voice
## acted. The ID is <script>_<nn> — the same string every run, on every machine
## — so a recorded take dropped in at res://audio/vo/<id>.ogg is found and
## played automatically, and the line then holds until the take finishes
## instead of for a fixed reading time. Nothing about the script has to change
## when the audio arrives. tools/export_vo_script.gd writes the whole chapter
## out as a numbered recording script.

signal finished
signal line_started(role: int, id: String)

enum { KNIGHT, PURIST, WORLD }

const CHAR_TIME := 0.028     ## seconds per character while typing out
const HOLD_MIN := 0.55       ## shortest a finished line stays up unprompted

const BubbleScript := preload("res://scripts/speech_bubble.gd")

const VO_DIR := "res://audio/vo/"
const BLIP := preload("res://audio/voice_blip.wav")
const START_CHIME := preload("res://audio/voice_start.wav")

## A blip every Nth revealed character. 1 is a machine gun, 6 is a stutter.
const BLIP_EVERY := 3

var lines: Array = []
var script_id := "line"
var index: int = -1
var shown: float = 0.0       ## how much of the current line is typed
var holding: float = 0.0
var active: bool = false

## Set by the level: given a role, hand back the body wearing it. Without this
## the system still runs — it just falls back to the caption.
var body_for: Callable = Callable()
var camera: Camera3D

## AUTO-ADVANCE, and why the beats use it.
##
## Arinze asked for the bubble to follow them when they walk — which it cannot
## do if talking freezes both players, as it did when dialogue was a box at the
## bottom of the screen. So a beat now plays WHILE they keep control, and the
## line moves on by itself instead of waiting for a button. That also removes an
## input clash: the "advance" key is the same key he carries her with.
##
## And it is how the finished game will behave anyway. Once a take exists for a
## line, the line holds for exactly as long as the take — which is what every
## voiced game does, and is the reason not to build the whole thing around a
## button press.
var auto_advance := false

var bubbles := {}            ## body node -> SpeechBubble
var _bubble: SpeechBubble    ## the one currently talking
var _last_blip := 0
var _vo: AudioStreamPlayer3D
var _vo_playing := false

# --- the caption, kept for WORLD lines and for anything with no body ---------
var panel: ColorRect
var lbl_who: Label
var lbl_text: Label
var lbl_prompt: Label


func setup(hud: CanvasLayer) -> void:
	panel = ColorRect.new()
	panel.color = Color(0.05, 0.06, 0.10, 0.82)
	panel.position = Vector2(200, 560)
	panel.size = Vector2(880, 104)
	panel.visible = false
	hud.add_child(panel)

	lbl_who = _mk(hud, 20, Vector2(228, 570), Vector2(600, 26), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_text = _mk(hud, 25, Vector2(228, 598), Vector2(824, 60), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_prompt = _mk(hud, 17, Vector2(228, 636), Vector2(824, 24), HORIZONTAL_ALIGNMENT_RIGHT)
	lbl_prompt.add_theme_color_override("font_color", Color(0.7, 0.72, 0.80))
	_hide()


func _mk(hud: CanvasLayer, size: int, pos: Vector2, dim: Vector2, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = align
	l.position = pos
	l.size = dim
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(l)
	return l


## Play a script. Each entry: [role, "text"].
## `id` names the script so every line in it gets a stable VO id.
func play(script: Array, id: String = "line", auto: bool = false) -> void:
	lines = script
	script_id = id
	auto_advance = auto
	index = -1
	active = true
	_advance()


## How long a finished line stays up when nobody is pressing anything. Long
## enough to read at a walk, short enough not to stall the scene.
func _hold_time(full: String) -> float:
	return clampf(0.55 + full.length() * 0.042, 1.1, 4.6)


## The id a recorded take should be filed under, e.g. "ch1_fire_04".
func line_id(i: int = -1) -> String:
	var n := index if i < 0 else i
	return "%s_%02d" % [script_id, n]


# ================================================================== BUBBLES ==
## One bubble per body, made once and reused. Building them per line meant a
## SubViewport allocation in the middle of a beat, which stutters.
func _bubble_for(body: Node3D, role: int) -> SpeechBubble:
	if bubbles.has(body):
		return bubbles[body]
	var b: SpeechBubble = BubbleScript.new()
	body.get_parent().add_child(b)
	b.name = "Bubble_" + str(body.name)
	b.setup(_speaker_color(role))
	b.target = body
	b.cam = camera
	bubbles[body] = b
	return b


func _current_body() -> Node3D:
	if not body_for.is_valid():
		return null
	var role: int = int(lines[index][0])
	if role == WORLD:
		return null
	var b = body_for.call(role)
	return b as Node3D


func _advance() -> void:
	index += 1
	_stop_vo()
	if _bubble != null:
		_bubble.hide_bubble()
		_bubble = null
	if index >= lines.size():
		active = false
		_hide()
		finished.emit()
		return
	shown = 0.0
	holding = 0.0
	_last_blip = 0

	var role: int = int(lines[index][0])
	var body := _current_body()
	var full := _full_text()

	if body != null:
		# A bubble over the head of whoever said it.
		_bubble = _bubble_for(body, role)
		_bubble.say(full)
		_hide()                      # the caption stays out of the way
	else:
		# WORLD lines, or a body we could not resolve — fall back to a caption
		# rather than dropping the line on the floor.
		panel.visible = true
		lbl_who.visible = true
		lbl_text.visible = true
		lbl_prompt.visible = true
		lbl_who.text = _speaker_name(role)
		lbl_who.add_theme_color_override("font_color", _speaker_color(role))

	_start_voice(role, body)
	line_started.emit(role, line_id())


# ==================================================================== VOICE ==
## THE PLACEHOLDER VOICE, and the hook the real one drops into.
##
## If a recorded take exists at res://audio/vo/<line id>.ogg it plays and the
## line waits for it. If it does not — which is every line today — the character
## babbles: a short blip every few letters, pitched to the speaker. It is the
## oldest trick in the genre and it does the one job that matters, which is
## telling you that a specific person on screen is talking right now.
func _start_voice(role: int, body: Node3D) -> void:
	if _vo == null:
		_vo = AudioStreamPlayer3D.new()
		_vo.unit_size = 14.0
		_vo.max_db = 3.0
		add_child(_vo)
	if body != null:
		_vo.global_position = body.global_position + Vector3(0, 1.2, 0)

	var take := VO_DIR + line_id() + ".ogg"
	if ResourceLoader.exists(take):
		_vo.stream = load(take)
		_vo.pitch_scale = 1.0
		_vo.volume_db = 0.0
		_vo.play()
		_vo_playing = true
		return

	_vo_playing = false
	_vo.stream = START_CHIME
	_vo.pitch_scale = _voice_pitch(role) * 1.05
	_vo.volume_db = -9.0
	_vo.play()


func _stop_vo() -> void:
	if _vo != null and _vo.playing:
		_vo.stop()
	_vo_playing = false


## His voice sits lower than hers. Which body that is depends on the casting,
## so the pitch follows the BODY, not the role.
func _voice_pitch(role: int) -> float:
	var who := -1
	if role == KNIGHT:
		who = Casting.knight
	elif role == PURIST:
		who = Casting.purist
	if who == Casting.HE:
		return 0.80
	if who == Casting.SHE:
		return 1.18
	return 1.0


func _blip(role: int) -> void:
	if _vo_playing:
		return                       # a real take is speaking; do not babble over it
	var p := AudioStreamPlayer3D.new()
	p.stream = BLIP
	# a few percent of wobble per blip, or a repeated sample reads as a buzzer
	p.pitch_scale = _voice_pitch(role) * randf_range(0.94, 1.07)
	p.volume_db = -13.0
	p.unit_size = 12.0
	add_child(p)
	if _bubble != null and _bubble.target != null:
		p.global_position = _bubble.target.global_position + Vector3(0, 1.2, 0)
	p.play()
	p.finished.connect(p.queue_free)


## Roles resolve to bodies here, and nowhere else.
func _speaker_name(role: int) -> String:
	match role:
		KNIGHT:
			return "HE" if Casting.knight == Casting.HE else "SHE"
		PURIST:
			return "HE" if Casting.purist == Casting.HE else "SHE"
	return ""


func _speaker_color(role: int) -> Color:
	var who := -1
	if role == KNIGHT:
		who = Casting.knight
	elif role == PURIST:
		who = Casting.purist
	if who == Casting.HE:
		return Color(0.62, 0.80, 1.0)
	if who == Casting.SHE:
		return Color(1.0, 0.68, 0.80)
	return Color(0.80, 0.82, 0.88)


func _full_text() -> String:
	var t := str(lines[index][1])
	t = t.replace("{dog}", Casting.dog_name if Casting.dog_name != "" else "the dog")
	t = t.replace("{them}", "babe")
	return t


func _process(delta: float) -> void:
	if not active:
		return

	var full := _full_text()
	var role: int = int(lines[index][0])
	var skip := Input.is_action_just_pressed("p1_action") or Input.is_action_just_pressed("p2_action") \
		or Input.is_action_just_pressed("p1_jump") or Input.is_action_just_pressed("p2_jump")

	if _bubble != null:
		_bubble.cam = camera
		_bubble.keep_in_frame(camera)

	if shown < full.length():
		shown += delta / CHAR_TIME
		if skip:
			shown = full.length()      # first press finishes the line
		var n := mini(int(shown), full.length())
		_draw(n, full)
		# a blip every few letters, but never on a space — a blip on a space
		# sounds like a hiccup
		if n - _last_blip >= BLIP_EVERY and n > 0:
			_last_blip = n
			if full[n - 1] != " ":
				_blip(role)
		if _bubble == null:
			lbl_prompt.text = ""
	else:
		_draw(full.length(), full)
		holding += delta
		# With a real take the line holds until the take finishes. Without one
		# it holds for a readable minimum and then waits for you.
		var vo_running: bool = _vo_playing and _vo != null and _vo.playing
		var ready: bool = holding >= HOLD_MIN and not vo_running
		if _bubble == null:
			lbl_prompt.text = ("" if auto_advance else ("▸  press to continue" if ready else ""))
		if auto_advance:
			# a take, when there is one, owns the timing completely
			if not vo_running and holding >= _hold_time(full):
				_advance()
		elif skip and ready:
			_advance()


func _draw(n: int, full: String) -> void:
	if _bubble != null:
		_bubble.set_revealed(n)
	else:
		lbl_text.text = full.substr(0, n)


func _hide() -> void:
	if panel:
		panel.visible = false
		lbl_who.visible = false
		lbl_text.visible = false
		lbl_prompt.visible = false


## Called when a beat is cut short (the playcheck harness does this).
func hide_all() -> void:
	_hide()
	_stop_vo()
	for b in bubbles.values():
		(b as SpeechBubble).hide_bubble()
	_bubble = null
