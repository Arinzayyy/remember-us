extends Node3D
## AN OBJECT THAT IS NOT THE SAME OBJECT FOR BOTH OF THEM.
##
## Chapter 3 — the mirror. What each of them sees is shaped by what they are.
## He walks up and there is a bridge. She walks up and there is nothing.
## Neither of them is lying.
##
## THE ONE-SCREEN SOLVE: you cannot render two worlds on one television, so
## the object simply becomes whoever is closest. Each player only ever sees
## their OWN version — which means the only way to learn what your partner
## sees is to be told. Exactly like the emotion system: the secret lives in
## the room, not on the screen.
##
## And the puzzle falls out of it for free: if the bridge only exists while
## HE is standing near it, then he has to hold position underneath while SHE
## walks across something she cannot see. One of them acts. The other trusts.

const RANGE := 9.0            ## how close you must be to impose your version
const CONTEST_MARGIN := 0.9   ## closer than this and neither version wins
const FLICKER_HZ := 7.0

enum { NOBODY, HIS, HERS, CONTESTED }

var p1: Node3D                # he
var p2: Node3D                # she

var _his_view: MeshInstance3D
var _her_view: MeshInstance3D
var _ghost: MeshInstance3D    # what it looks like when nobody is near
var _body: StaticBody3D
var _label: Label3D
var _state: int = NOBODY
var _clock := 0.0


## his_solid: does HIS version physically exist? (hers is assumed not to)
func setup(size: Vector3, his_colour: Color, her_colour: Color,
		his_label: String, her_label: String) -> void:
	_his_view = _make_mesh(size, his_colour, false)
	_her_view = _make_mesh(size * Vector3(1.0, 0.25, 1.0), her_colour, true)
	_ghost    = _make_mesh(size, Color(0.5, 0.52, 0.6), true)

	# Only HIS version is solid. Hers is a suggestion of a thing.
	_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	_body.add_child(cs)
	add_child(_body)

	_label = Label3D.new()
	_label.position = Vector3(0, size.y * 0.5 + 0.9, 0)
	_label.font_size = 64
	_label.pixel_size = 0.006
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.modulate = Color(1, 1, 1, 0.9)
	_label.outline_size = 18
	add_child(_label)

	set_meta("his_label", his_label)
	set_meta("her_label", her_label)
	_apply(NOBODY)


func _make_mesh(size: Vector3, col: Color, transparent: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.22
	mi.material_override = mat
	mi.visible = false
	add_child(mi)
	return mi


func _physics_process(delta: float) -> void:
	if p1 == null or p2 == null:
		return
	_clock += delta

	var d1 := global_position.distance_to(p1.global_position)
	var d2 := global_position.distance_to(p2.global_position)
	var near1 := d1 <= RANGE
	var near2 := d2 <= RANGE

	var want := NOBODY
	if near1 and near2:
		# Both of them are looking at it. It cannot decide either.
		want = CONTESTED if absf(d1 - d2) < CONTEST_MARGIN else (HIS if d1 < d2 else HERS)
	elif near1:
		want = HIS
	elif near2:
		want = HERS

	if want != _state:
		_apply(want)

	# The contested state is the joke: the thing flickers between two truths
	# while they both stand there insisting.
	if _state == CONTESTED:
		var on := fmod(_clock * FLICKER_HZ, 2.0) < 1.0
		_his_view.visible = on
		_her_view.visible = not on
		_body.get_child(0).disabled = not on


func _apply(s: int) -> void:
	_state = s
	_ghost.visible = s == NOBODY
	_his_view.visible = s == HIS
	_her_view.visible = s == HERS
	var solid: bool = s == HIS
	(_body.get_child(0) as CollisionShape3D).disabled = not solid

	match s:
		HIS:       _label.text = str(get_meta("his_label"))
		HERS:      _label.text = str(get_meta("her_label"))
		CONTESTED: _label.text = "...?"
		_:         _label.text = ""
