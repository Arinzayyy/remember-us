extends Node3D
## CHAPTER 1 BUILDER — this exists to be BAKED, then never used again.
##
## Run tools/bake_chapter1.tscn once and it writes scenes/chapter1.tscn: a real
## Godot scene tree with real nodes you can click, drag, duplicate and delete in
## the editor. After that, edit the SCENE, not this file.
##
## THREE things make the baked scene pleasant to edit:
##   1. ONE shared unit-cube mesh, one unit sphere, one unit cylinder. Every
##      blocky thing is that primitive, scaled — so you resize with the gizmo.
##   2. SHARED MATERIALS. Change mat_leaf_near once and every near tree changes.
##   3. KIT MODELS are real instanced scenes. Select one, swap its Scene File
##      in the inspector, and it becomes a different tree.
##
## THE VALUE RULE, which is what actually sells depth:
##      foreground  z+4.6   nearly black, no texture — pure shape
##      near band   z-9     dark, texture kept
##      mid band    z-32    mid value, texture DROPPED (it can't be seen anyway)
##      far band    z-84    nearly sky
## A kit model dropped in raw is lit for a hero object, so it lands at the wrong
## value for every band except the camp. _kit() re-tints it to its band.

var bake_owner: Node = null      # set by the baker so nodes actually save
var _rng := RandomNumberGenerator.new()
var _cube := BoxMesh.new()
var _ball := SphereMesh.new()
var _tube := CylinderMesh.new()
var _pill := CapsuleMesh.new()
var M := {}                       # shared materials by name

const KIT := "res://art/kits/nature/glTF/%s.gltf"
## Four CC0 kits, all Quaternius, so nothing clashes. A model name with a "/"
## in it is looked up in one of the other three; a bare name is the nature kit.
const KITS := {
	"survival": "res://art/kits/survival/%s.glb",
	"props":    "res://art/kits/props/%s.gltf",
	"village":  "res://art/kits/village/%s.gltf",
}
var _band_shader: Shader = preload("res://art/kits/band_tint.gdshader")
var _prop_shader: Shader = preload("res://art/kits/prop_tone.gdshader")
var _prison_shader: Shader = preload("res://art/kits/prison.gdshader")
var _sky_shader: Shader = preload("res://art/kits/night_sky.gdshader")
const CampfireScript := preload("res://scripts/campfire.gd")

var g_atmos: Node3D
var g_terrain: Node3D
var g_far: Node3D
var g_mid: Node3D
var g_near: Node3D
var g_camp: Node3D
var g_fore: Node3D


func _ready() -> void:
	if bake_owner == null:
		build()                   # running the scene directly still works


# =================================================================== SETUP ==
## `mat_name`, not `name` — every Node already has a `name` property, so a
## parameter called that shadows it and Godot warns on every single one.
func _mat(mat_name: String, col: Color, rough: float = 0.92,
		emit: Color = Color(0, 0, 0), emit_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_color = col
	m.roughness = rough
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
	M[mat_name] = m
	return m


func _materials() -> void:
	_mat("mat_path",        Color(0.255, 0.210, 0.140))
	_mat("mat_grass",       Color(0.105, 0.175, 0.100))
	_mat("mat_grass_far",   Color(0.115, 0.190, 0.110))
	_mat("mat_leaf_near",   Color(0.075, 0.135, 0.080))
	_mat("mat_trunk_near",  Color(0.085, 0.070, 0.055))
	_mat("mat_leaf_mid",    Color(0.17, 0.27, 0.18))
	_mat("mat_trunk_mid",   Color(0.17, 0.15, 0.13))
	_mat("mat_hill_mid",    Color(0.19, 0.29, 0.19))
	_mat("mat_leaf_far",    Color(0.24, 0.34, 0.29))
	_mat("mat_trunk_far",   Color(0.24, 0.28, 0.28))
	_mat("mat_hill_far",    Color(0.60, 0.68, 0.73))
	_prison_mat("mat_prison",      Color(0.262, 0.282, 0.356))
	_prison_mat("mat_prison_dark", Color(0.172, 0.186, 0.244))
	_prison_mat("mat_prison_lid",  Color(0.118, 0.128, 0.172))
	_prison_mat("mat_prison_rib",  Color(0.330, 0.352, 0.428))
	_prison_mat("mat_prison_deep", Color(0.070, 0.078, 0.108))
	_mat("mat_seam_dim",    Color(0.70, 0.60, 0.36), 0.6, Color(0.95, 0.78, 0.42), 0.55)
	_mat("mat_seam",        Color(0.92, 0.84, 0.54), 0.5, Color(1.0, 0.86, 0.48), 1.6)
	_mat("mat_rock",        Color(0.34, 0.34, 0.31))
	_mat("mat_pathstone",   Color(0.30, 0.26, 0.19))
	_mat("mat_stone",       Color(0.50, 0.48, 0.44))
	_mat("mat_wood",        Color(0.52, 0.38, 0.24))
	_mat("mat_wood_dark",   Color(0.34, 0.25, 0.17))
	_mat("mat_cloth",       Color(0.52, 0.48, 0.38))
	_mat("mat_cloth_dirty", Color(0.34, 0.31, 0.24))
	_mat("mat_leather",     Color(0.36, 0.24, 0.15))
	_mat("mat_ash",         Color(0.14, 0.12, 0.11))
	_mat("mat_char",        Color(0.11, 0.10, 0.10))
	_mat("mat_dark",        Color(0.08, 0.09, 0.10))
	_mat("mat_foliage",     Color(0.13, 0.28, 0.14))
	_mat("mat_silhouette",  Color(0.05, 0.08, 0.07))
	_mat("mat_verge_dark",  Color(0.07, 0.12, 0.08))
	_mat("mat_bedroll_a",   Color(0.30, 0.23, 0.18))
	_mat("mat_bedroll_b",   Color(0.22, 0.25, 0.24))
	# The 41 marks are the one thing in the chapter a player has to be able to
	# COUNT, from about nine units away, at night. Plain albedo lost them into
	# the trunk; a little emission makes them catch like fresh cuts in bark.
	_mat("mat_chalk",       Color(0.88, 0.85, 0.74), 0.9, Color(0.95, 0.90, 0.76), 0.55)
	_mat("mat_smoke",       Color(0.86, 0.86, 0.84))
	_mat("mat_iron",        Color(0.22, 0.20, 0.19), 0.6)


## The prison's own material: fog-disabled, so distance cannot soften it.
func _prison_mat(mat_name: String, col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = mat_name
	m.shader = _prison_shader
	m.set_shader_parameter("tone", col)
	M[mat_name] = m
	return m


func _own(n: Node) -> void:
	if bake_owner != null:
		n.owner = bake_owner


func _group(n: String) -> Node3D:
	var g := Node3D.new()
	add_child(g)
	g.name = n          # AFTER add_child — before it, Godot overwrites with @Node3D@N
	_own(g)
	return g


func _node(parent: Node3D, nm: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	n.name = nm
	_own(n)
	return n


# ------------------------------------------------------------- PRIMITIVES --
## Every box in this level is the same unit cube, scaled. Same for the sphere,
## the cylinder and the capsule. Resize in the editor with the scale gizmo.
func _prim(parent: Node3D, nm: String, mesh: Mesh, pos: Vector3, size: Vector3,
		mat: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = M[mat]
	mi.position = pos
	mi.rotation = rot
	mi.scale = size
	parent.add_child(mi)
	mi.name = nm
	_own(mi)
	return mi


func _box(parent: Node3D, nm: String, pos: Vector3, size: Vector3, mat: String,
		solid: bool = false, yaw: float = 0.0) -> Node3D:
	if not solid:
		return _prim(parent, nm, _cube, pos, size, mat, Vector3(0, yaw, 0))

	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)
	body.name = nm
	_own(body)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	cs.name = "Collision"
	_own(cs)

	var mi := MeshInstance3D.new()
	mi.mesh = _cube
	mi.material_override = M[mat]
	mi.scale = size
	body.add_child(mi)
	mi.name = "Mesh"
	_own(mi)
	return body


func _sph(parent: Node3D, nm: String, pos: Vector3, size: Vector3, mat: String,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _prim(parent, nm, _ball, pos, size, mat, rot)


func _cyl(parent: Node3D, nm: String, pos: Vector3, size: Vector3, mat: String,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _prim(parent, nm, _tube, pos, size, mat, rot)


func _cap(parent: Node3D, nm: String, pos: Vector3, size: Vector3, mat: String,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _prim(parent, nm, _pill, pos, size, mat, rot)


## An invisible wall. Used where the VISUAL is a cluster of kit plants but the
## thing still has to physically stop him.
func _blocker(parent: Node3D, nm: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)
	body.name = nm
	_own(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	cs.name = "Collision"
	_own(cs)
	return body


# -------------------------------------------------------------- KIT MODELS --
## Instance a Quaternius model and PUT IT IN ITS BAND.
##
## tint modes:
##   "hero"  — untouched. Camp props only: this is the stuff they walk up to.
##   "dark"  — texture kept, albedo multiplied down. Rocks and bare wood, where
##             the kit's own colours are already neutral.
##   "flat"  — REPAINTED to the band colour, alpha kept. Near and mid.
##   "solid" — repainted near-black. Foreground silhouettes.
##
## Surfaces are overridden one at a time (not material_override) so a tree keeps
## bark and leaves as two separate materials you can still click and change.
func _kit(parent: Node3D, nm: String, model: String, pos: Vector3,
		scale: float = 1.0, yaw: float = 0.0, tint: String = "hero",
		leaf_mat: String = "", trunk_mat: String = "") -> Node3D:
	var path := KIT % model
	if "/" in model:
		var bits := model.split("/")
		path = KITS[bits[0]] % bits[1]
	var ps: PackedScene = load(path)
	if ps == null:
		push_warning("kit model missing: %s" % path)
		return null
	# GEN_EDIT_STATE_INSTANCE is not optional here. Plain instantiate() throws
	# away the link back to the .gltf, so when this bakes, every re-tinted tree
	# gets its full mesh inlined into the .tscn (5 MB and unlinked from the kit).
	# With it, the .tscn stores one line per changed material instead.
	var inst := ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * scale
	parent.add_child(inst)
	inst.name = nm
	_own(inst)            # ONLY the root — children belong to the sub-scene

	if tint != "hero":
		_retint(inst, tint, leaf_mat, trunk_mat)
		# A re-tinted model needs its INSIDES saved too, or the paint is lost
		# the moment this bakes. Owning the sub-nodes is exactly what the editor
		# does when you tick "Editable Children" — the .tscn stores the changed
		# properties only, and the model itself stays a linked instance.
		if bake_owner != null:
			# THIS is the line that makes it stick. Without set_editable_instance
			# the .tscn has nowhere to record changes to a linked model's insides,
			# so pack() gives up and inlines the whole mesh — a 5 MB scene file.
			bake_owner.set_editable_instance(inst, true)
	return inst


func _retint(root: Node, tint: String, leaf_mat: String, trunk_mat: String) -> void:
	var stack: Array = [root]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		if nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			for s in range(mi.mesh.get_surface_count()):
				var src := mi.mesh.surface_get_material(s) as StandardMaterial3D
				var is_leaf := src != null and (
					src.resource_name.begins_with("Leaves")
					or src.resource_name.begins_with("Grass"))
				var made := _band_material(src, is_leaf, tint, leaf_mat, trunk_mat)
				if made != null:
					mi.set_surface_override_material(s, made)
		for c in nd.get_children():
			stack.append(c)


## Band materials are SHARED. A forest of 90 trees would otherwise write 200
## separate materials into the .tscn — a file you cannot re-colour by hand and
## an engine that cannot batch. Cached by band + texture, so changing
## `mat_leaf_mid` on ONE material in the inspector repaints the whole mid band.
var _band_cache := {}

func _band_material(src: StandardMaterial3D, is_leaf: bool, tint: String,
		leaf_mat: String, trunk_mat: String) -> Material:
	# The flame is left exactly as the kit painted it, and NOT cached — the cache
	# stamps resource_name on whatever it stores, and renaming the kit's own
	# "Fire" material is how campfire.gd loses track of which surface to animate.
	if tint == "flame" and src != null and src.resource_name == "Fire":
		return src
	var tex: Texture2D = src.albedo_texture if src != null else null
	var key := "%s|%s|%s" % [tint, (leaf_mat if is_leaf else trunk_mat),
		(tex.resource_path if tex != null else "none")]
	if _band_cache.has(key):
		return _band_cache[key]
	var made := _make_band_material(src, is_leaf, tint, leaf_mat, trunk_mat)
	made.resource_name = key
	_band_cache[key] = made
	return made


func _make_band_material(src: StandardMaterial3D, is_leaf: bool, tint: String,
		leaf_mat: String, trunk_mat: String) -> Material:
	if tint == "flame":
		# leave the flame surface exactly as the kit painted it; campfire.gd
		# replaces it at runtime with an emissive one and animates the energy.
		if src != null and src.resource_name == "Fire":
			return src
		return _band_material(src, is_leaf, "prop", leaf_mat, trunk_mat)

	if tint == "prop":
		# CAMP PROPS, and the two kits behave differently.
		#
		# Fantasy Props / Medieval Village keep all their colour in the TEXTURE,
		# so tinting albedo_color does nothing — it has to be done in a shader.
		# The Survival GLBs are the opposite: flat named materials, no texture at
		# all, so running them through the shader painted every one of them white.
		# Branch on which kind it is.
		if src != null and src.albedo_texture != null:
			var pm := ShaderMaterial.new()
			pm.shader = _prop_shader
			pm.set_shader_parameter("tex", src.albedo_texture)
			if src.resource_name == "Fire":
				pm.set_shader_parameter("saturation", 0.0)
				pm.set_shader_parameter("value", 0.42)
			return pm

		var fm := StandardMaterial3D.new()
		fm.roughness = 0.94
		var c := src.albedo_color if src != null else Color.WHITE
		# the Survival bonfire ships LIT. This camp has been cold a long time.
		if src != null and src.resource_name == "Fire":
			fm.albedo_color = M["mat_ash"].albedo_color
			return fm
		var mid := (c.r + c.g + c.b) / 3.0
		fm.albedo_color = Color(lerpf(mid, c.r, 0.62) * 0.88,
			lerpf(mid, c.g, 0.62) * 0.88,
			lerpf(mid, c.b, 0.62) * 0.88, c.a)
		return fm

	if tint == "dark":
		# Keep the texture and pull the value down. Only right where the model's
		# own colours are already neutral — rocks, bare wood.
		var d := StandardMaterial3D.new()
		d.roughness = 0.96
		if src != null:
			d.albedo_texture = src.albedo_texture
			d.albedo_color = src.albedo_color * (0.62 if is_leaf else 0.70)
			d.transparency = src.transparency
			d.alpha_scissor_threshold = src.alpha_scissor_threshold
			d.cull_mode = src.cull_mode
		return d

	# "flat" and "solid" REPAINT. See art/kits/band_tint.gdshader for why this
	# cannot be done with a StandardMaterial3D.
	var sm := ShaderMaterial.new()
	sm.shader = _band_shader
	if src != null:
		sm.set_shader_parameter("cut", src.albedo_texture)
	var col: Color
	if tint == "solid":
		col = M["mat_silhouette"].albedo_color
	else:
		col = M[leaf_mat if is_leaf else trunk_mat].albedo_color
	sm.set_shader_parameter("tint", col)
	return sm


# =================================================================== BUILD ==
func build() -> void:
	_rng.seed = 20260825
	_cube.size = Vector3.ONE
	_ball.radius = 0.5
	_ball.height = 1.0
	_ball.radial_segments = 20
	_ball.rings = 10
	_tube.top_radius = 0.5
	_tube.bottom_radius = 0.5
	_tube.height = 1.0
	_tube.radial_segments = 16
	_pill.radius = 0.5
	_pill.height = 2.0
	_pill.radial_segments = 14
	_pill.rings = 6
	_materials()

	g_atmos   = _group("Atmosphere")
	g_terrain = _group("Terrain")
	g_far     = _group("FarBand")
	g_mid     = _group("MidBand")
	g_near    = _group("NearBand")
	g_camp    = _group("Camp")
	g_fore    = _group("Foreground")

	_atmosphere()
	_terrain()
	_far()
	_mid()
	_near()
	_camp()
	_fore()
	_camera()


func _atmosphere() -> void:
	# NIGHT. No clouds, by request — the sky is a gradient, a star field and a
	# moon, all in one shader (art/kits/night_sky.gdshader). The moon is the key
	# light; the campfire is the only warm one, and it is the only light in the
	# level the players own.
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = _sky_shader
	sky_mat.set_shader_parameter("zenith",  Color(0.038, 0.056, 0.130))
	sky_mat.set_shader_parameter("horizon", Color(0.120, 0.163, 0.262))
	sky_mat.set_shader_parameter("ground",  Color(0.040, 0.050, 0.075))
	sky_mat.set_shader_parameter("moon_dir", Vector3(0.40, 0.46, -0.79))
	sky_mat.set_shader_parameter("star_bright", 5.8)
	sky_mat.set_shader_parameter("star_amount", 0.30)
	sky_mat.set_shader_parameter("star_scale", 330.0)
	sky_mat.set_shader_parameter("star_size", 0.115)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 4.85          # the sky is dark, so this is not "bright"
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 2.4
	e.tonemap_exposure = 1.35
	e.ssao_enabled = true
	e.ssao_intensity = 1.1
	e.ssao_radius = 1.1
	e.glow_enabled = true
	e.glow_intensity = 0.85               # the fire and the seam should bloom
	e.glow_bloom = 0.22
	e.glow_hdr_threshold = 0.75
	e.fog_enabled = true
	e.fog_light_color = Color(0.202, 0.260, 0.382)
	e.fog_density = 0.0060
	e.fog_sky_affect = 0.0
	e.fog_aerial_perspective = 0.22
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.05
	e.adjustment_contrast = 1.06
	env.environment = e
	g_atmos.add_child(env)
	env.name = "WorldEnvironment"
	_own(env)

	# MOONLIGHT. Cool, weak, and coming from where the moon actually is.
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-27, -152, 0)
	moon.light_color = Color(0.60, 0.72, 1.0)
	moon.light_energy = 2.65
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 110.0
	moon.shadow_blur = 1.6
	g_atmos.add_child(moon)
	moon.name = "KeyLight"
	_own(moon)

	# MOONLIGHT POOLS ON THE UPPER SHELF.
	#
	# The camp has the fire. Everything above the cliff had nothing at all: the
	# moon comes from behind-right, so every rock face turned toward the camera
	# on the shelf rendered as a flat black wedge, and at the tally tree one of
	# the two players simply vanished into it. These are the gaps in the canopy
	# that the moon comes through — cool, weak, no shadows, and placed at the
	# three things up there you actually have to look at.
	for pool in [[64.0, "Boots"], [78.0, "Tally"], [90.0, "Beds"], [126.0, "Gate"]]:
		var pl := OmniLight3D.new()
		pl.position = Vector3(pool[0], 11.0, 3.0)
		pl.light_color = Color(0.56, 0.68, 1.0)
		pl.light_energy = 1.45
		pl.omni_range = 22.0
		pl.omni_attenuation = 1.1
		pl.shadow_enabled = false
		g_atmos.add_child(pl)
		pl.name = "MoonPool" + str(pool[1])
		_own(pl)

	# a hair of skylight from the opposite side so nothing goes to pure black
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-14, 34, 0)
	fill.light_color = Color(0.38, 0.50, 0.82)
	fill.light_energy = 0.74
	g_atmos.add_child(fill)
	fill.name = "FillLight"
	_own(fill)


# ======================================================== LEVEL GEOMETRY ====
## THE SHAPE OF CHAPTER 1, and the only place it is defined.
##
## Up to now the camp sat on one flat 160-unit slab, which is why it was a
## beautiful place and not a level. The chapter now has three floors:
##
##   LOWER CAMP   x -34 -> 61    top 0.0    fire, cups, well, slab, foliage
##   THE CLIFF    x 61           4.0 high   he rises 2.24, she rises 3.39.
##                                          NEITHER of them clears it. This is
##                                          the wall the throw exists for.
##   UPPER SHELF  x 61 -> 92     top 4.0    her boots, the tally tree, the beds
##   THE CHASM    x 92 -> 112    20.0 wide  a plain throw carries 18.41 and
##                                          falls 1.6 short of the far lip. Her
##                                          air jump is the only way over.
##   FAR SIDE     x 112 -> 130   top 4.0    the gate
##
## Every number above was simulated frame by frame out of player.gd, not
## derived on paper. Change one and the chapter stops working.
const GROUND_TOP := 0.0
const SHELF_TOP := 4.0
const CLIFF_X := 61.0
const CHASM_A := 92.0
const CHASM_B := 112.0
const LEVEL_END := 142.0


## What the player stands on at a given x, or NAN over the chasm. Every scatter
## pass below asks this instead of assuming y = 0, so grass and stones follow
## the terrain up onto the shelf instead of floating at the old ground line.
func _ground_y(x: float) -> float:
	if x >= CHASM_A and x <= CHASM_B:
		return NAN
	return SHELF_TOP if x >= CLIFF_X else GROUND_TOP


## Same steps, but never NAN — decoration only needs to know which floor it is
## standing over, and a scatter loop should not have to handle a hole.
func _step_y(x: float) -> float:
	return SHELF_TOP if x >= CLIFF_X else GROUND_TOP


func _in_chasm(x: float, half_width: float = 0.0) -> bool:
	return x + half_width > CHASM_A and x - half_width < CHASM_B


func _terrain() -> void:
	# --- the three floors, each a real collider ---
	_box(g_terrain, "PathLow", Vector3(13.5, -1.0, 0), Vector3(95, 2.0, 9),
		"mat_path", true)                                    # x -34 -> 61
	_box(g_terrain, "Shelf", Vector3(76.5, 1.5, 0), Vector3(31, 5.0, 9),
		"mat_path", true)                                    # x  61 -> 92, top 4
	_box(g_terrain, "FarSide", Vector3(127, 1.5, 0), Vector3(30, 5.0, 9),
		"mat_path", true)                                    # x 112 -> 142, top 4

	# The grass bank behind the track follows the same steps, or the shelf looks
	# like a slab floating in a field.
	_box(g_terrain, "BankLow",  Vector3(13.5, -1.20, -7.5), Vector3(95, 2.0, 7), "mat_grass")
	_box(g_terrain, "BankShelf", Vector3(76.5, 1.30, -7.5), Vector3(31, 5.0, 7), "mat_grass")
	_box(g_terrain, "BankFar",  Vector3(127, 1.30, -7.5),  Vector3(30, 5.0, 7), "mat_grass")
	_box(g_terrain, "GroundFar", Vector3(46, -2.4, -46),   Vector3(320, 1.6, 92), "mat_grass_far")

	# THE CLIFF FACE and THE CHASM WALLS. Bare rock, darker than the path, so
	# the eye reads "you cannot walk up that" before the legs find out.
	_box(g_terrain, "CliffFace", Vector3(60.6, 1.5, 0), Vector3(1.2, 5.0, 9.4), "mat_rock")
	_box(g_terrain, "ChasmWallA", Vector3(91.6, 1.5, 0), Vector3(1.2, 5.0, 9.4), "mat_rock")
	_box(g_terrain, "ChasmWallB", Vector3(112.4, 1.5, 0), Vector3(1.2, 5.0, 9.4), "mat_rock")

	# Rubble at the foot of the cliff — a clean vertical cut reads as quarried,
	# and nobody quarried this.
	var scree := _node(g_terrain, "Scree", Vector3.ZERO)
	for i in range(7):
		_kit(scree, "Scree%d" % i, ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"][i % 3],
			Vector3(CLIFF_X - _rng.randf_range(0.4, 3.6), -0.25,
				_rng.randf_range(-3.4, 3.0)),
			_rng.randf_range(0.7, 1.5), _rng.randf_range(0, TAU), "dark")

	# The chasm has no floor you can see. A dark plate a long way down is all the
	# depth cue it needs, and it stops the sky showing through the gap.
	_box(g_terrain, "ChasmDark", Vector3(102, -11.0, -2.0), Vector3(22, 3.0, 22), "mat_dark")

	# THE SEAM. Where the path meets the grass there was a razor-straight line
	# running the full width of every screenshot — the single most artificial
	# thing in the shot. These are low mounds sitting on that line to break it.
	var mounds := _node(g_terrain, "Verge", Vector3.ZERO)
	for i in range(18):
		var mx := -14.0 + i * 7.4 + _rng.randf_range(-2.2, 2.2)
		if _in_chasm(mx, 5.5):
			continue
		_sph(mounds, "Mound%d" % i,
			Vector3(mx, _ground_y(mx) - 0.85 + _rng.randf_range(-0.15, 0.10),
				-4.6 + _rng.randf_range(-1.2, 1.2)),
			Vector3(_rng.randf_range(5.0, 11.0), _rng.randf_range(1.1, 2.0),
				_rng.randf_range(3.4, 5.6)), "mat_grass")

	# Grass creeping back into the track. Nobody has walked this in a long time,
	# and an unbroken strip of clean dirt says the opposite.
	var creep := _node(g_terrain, "TrackCreep", Vector3.ZERO)
	var creepers := ["Grass_Common_Short", "Grass_Wispy_Tall", "Grass_Common_Tall"]
	for i in range(26):
		var cx := -14.0 + i * 6.0 + _rng.randf_range(-2.6, 2.6)
		if _in_chasm(cx, 1.5):
			continue
		_kit(creep, "Creep%d" % i, creepers[i % 3],
			Vector3(cx, _ground_y(cx) - 0.05, _rng.randf_range(-3.6, 3.4)),
			_rng.randf_range(0.35, 0.62), _rng.randf_range(0, TAU),
			"flat", "mat_leaf_near", "mat_trunk_near")

	# Worn stone showing through the dirt, so the path is not one flat colour.
	var worn := _node(g_terrain, "PathStones", Vector3.ZERO)
	for i in range(8):
		var wx := -6.0 + i * 18.0 + _rng.randf_range(-4, 4)
		if _in_chasm(wx, 2.5):
			continue
		_kit(worn, "Worn%d" % i, "RockPath_Round_Wide",
			Vector3(wx, _ground_y(wx) - 0.14, _rng.randf_range(-2.6, 2.0)),
			_rng.randf_range(0.7, 1.1), _rng.randf_range(0, TAU),
			"flat", "mat_pathstone", "mat_pathstone")


func _far() -> void:
	# Hills are squashed spheres, not boxes. A box on the horizon reads as a
	# building; a dome reads as land. Cheap fix, big difference.
	for i in range(10):
		var x := -40.0 + i * 26.0 + _rng.randf_range(-6, 6)
		var h := _rng.randf_range(42.0, 58.0)
		var w := _rng.randf_range(62.0, 96.0)
		_sph(g_far, "Hill%d" % i, Vector3(x, -8.0, -84 + _rng.randf_range(-8, 8)),
			Vector3(w, h, 34), "mat_hill_far")

	# --- THE PRISON -----------------------------------------------------------
	#
	# The first piece of real architecture in the game, so it is built like
	# architecture instead of stacked like crates. Three ideas do all the work:
	#
	#   ORDER.   Plinth, body, crown — three parts with different proportions and
	#            different treatment. Every building that reads well has them.
	#   RHYTHM.  Nine vertical ribs with recessed panels between. Repetition is
	#            how an eye decides something was designed rather than dumped.
	#   FOCUS.   Everything points at the seam. The ribs frame it, the crown
	#            presses down toward it, the two ribs beside it are heavier than
	#            the rest and carry a little of its light.
	#
	# It is a door that was shut and then buried in stone. That is the brief.
	var pr := _node(g_far, "PRISON", Vector3(52, 0, -72))

	# ---- PLINTH: three courses, each narrower, grounding the whole mass ----
	var plinth := _node(pr, "Plinth", Vector3.ZERO)
	_box(plinth, "Step1", Vector3(0, -3.0, 0), Vector3(48, 6.0, 30), "mat_prison_dark")
	_box(plinth, "Step2", Vector3(0,  1.4, 0), Vector3(43, 4.4, 27), "mat_prison_dark")
	_box(plinth, "Step3", Vector3(0,  4.6, 0), Vector3(38, 3.2, 24), "mat_prison")

	# ---- BODY: a tapering mass, 6 to 44 ----
	var body := _node(pr, "Body", Vector3.ZERO)
	_box(body, "Core1", Vector3(0, 13, 0), Vector3(32, 16, 21), "mat_prison")
	_box(body, "Core2", Vector3(0, 27, 0), Vector3(29, 13, 19), "mat_prison")
	_box(body, "Core3", Vector3(0, 38, 0), Vector3(26, 10, 17), "mat_prison")

	# ---- RIBS: nine of them across the front face, standing proud of it.
	# The two flanking the seam are heavier and pick up its glow.
	var ribs := _node(pr, "Ribs", Vector3.ZERO)
	for i in range(9):
		var t := (i - 4) / 4.0                      # -1 .. +1 across the face
		var rx := t * 13.0
		var flank: bool = absf(i - 4) == 1
		var centre: bool = i == 4
		if centre:
			continue                                 # the seam lives here
		var rw := 2.9 if flank else 1.7
		var rh := 40.0 - absf(t) * 7.0               # shoulders drop away
		_box(ribs, "Rib%d" % i, Vector3(rx, 4.0 + rh * 0.5, 10.4),
			Vector3(rw, rh, 2.2), "mat_prison_rib" if flank else "mat_prison")
		# a shadow-catching recess beside each rib
		_box(ribs, "Panel%d" % i, Vector3(rx, 4.0 + rh * 0.5, 9.0),
			Vector3(rw + 1.5, rh - 2.0, 1.0), "mat_prison_deep")

	# ---- THE SEAM. The only warm thing in the far band. ----
	var seam := _node(pr, "TheSeam", Vector3(0, 0, 0))
	_box(seam, "Slot",    Vector3(0, 17, 11.3), Vector3(2.4, 26, 1.4), "mat_seam")
	# light spilling out of it, stepping down the stone either side
	_box(seam, "SpillL",  Vector3(-2.3, 17, 10.9), Vector3(1.1, 24, 0.9), "mat_seam_dim")
	_box(seam, "SpillR",  Vector3( 2.3, 17, 10.9), Vector3(1.1, 24, 0.9), "mat_seam_dim")
	_box(seam, "Lintel",  Vector3(0, 31.5, 10.9), Vector3(7.0, 2.2, 1.6), "mat_prison_rib")
	_box(seam, "Threshold", Vector3(0, 3.4, 11.0), Vector3(9.0, 2.0, 2.4), "mat_prison_rib")

	# ---- CROWN: a cornice that overhangs, then a notched top so the sky line
	# is not a straight cut. The notches are what stop it reading as a box.
	var crown := _node(pr, "Crown", Vector3.ZERO)
	_box(crown, "CorniceLow",  Vector3(0, 44.2, 0), Vector3(34, 2.4, 23), "mat_prison_rib")
	_box(crown, "Cornice",     Vector3(0, 47.0, 0), Vector3(37, 3.6, 25), "mat_prison_lid")
	_box(crown, "CorniceCap",  Vector3(0, 49.6, 0), Vector3(33, 2.0, 22), "mat_prison_rib")
	for i in range(7):
		var nx := (i - 3) * 4.6
		var nh := 7.0 if i % 2 == 0 else 3.6
		_box(crown, "Merlon%d" % i, Vector3(nx, 50.6 + nh * 0.5, 0),
			Vector3(3.4, nh, 17), "mat_prison_lid")

	# ---- BUTTRESSES: bracing, not towers. They read as something holding shut.
	var but := _node(pr, "Buttresses", Vector3.ZERO)
	for sgn in [-1.0, 1.0]:
		var nm := "L" if sgn < 0.0 else "R"
		_box(but, "Buttress" + nm,     Vector3(sgn * 19.5, 22, 3), Vector3(6.5, 44, 15), "mat_prison_dark")
		_box(but, "ButtressFoot" + nm, Vector3(sgn * 21.0, 6,  4), Vector3(9.0, 14, 18), "mat_prison_dark")
		_box(but, "ButtressCap" + nm,  Vector3(sgn * 19.5, 45, 3), Vector3(8.0, 3.0, 17), "mat_prison_rib")

	# --- THE FAR TREELINE. Small, pale, almost sky. This is the edge of the
	# world; it only has to say "the woods keep going".
	var line := _node(g_far, "FarTreeline", Vector3.ZERO)
	var kinds := ["Pine_1", "Pine_3", "Pine_4", "CommonTree_1", "CommonTree_2",
		"CommonTree_4", "Pine_5", "CommonTree_5"]
	var n := 0
	for i in range(34):
		var x := -60.0 + i * 6.4 + _rng.randf_range(-2.6, 2.6)
		if _in_prison_gap(x, 13.0):
			continue
		_kit(line, "FarTree%d" % n, kinds[n % kinds.size()],
			Vector3(x, -2.0, -62.0 + _rng.randf_range(-7, 5)),
			_rng.randf_range(1.4, 2.2), _rng.randf_range(0, TAU),
			"flat", "mat_leaf_far", "mat_trunk_far")
		n += 1


## THE ONE PLACE THE WOODS OPEN.
##
## A camp in the woods means a treeline in every band — but the prison has to
## stay visible for the whole chapter, and a solid treeline swallowed it the
## first time I tried this. So the forest thins out on the sight-line to it.
## The gap is not decoration: the trees part exactly where the thing they
## should not be able to see is standing.
const PRISON_X := 52.0

func _in_prison_gap(x: float, half_width: float) -> bool:
	return absf(x - PRISON_X) < half_width


func _mid() -> void:
	# THE MID WOODS. Real tree shapes, flat mid-value paint — no texture out
	# here: at 40+ units it is only noise, and dropping it is what lets the
	# value lift toward the sky.
	var kinds := ["CommonTree_2", "Pine_1", "CommonTree_4", "Pine_3", "CommonTree_5",
		"CommonTree_1", "Pine_4", "TwistedTree_1", "CommonTree_3", "Pine_5",
		"TwistedTree_3", "DeadTree_1"]
	var n := 0
	for i in range(38):
		var x := -34.0 + i * 4.6 + _rng.randf_range(-2.2, 2.2)
		if _in_prison_gap(x, 11.0):
			continue
		# a second, deeper rank staggered behind the first
		var z := (-30.0 if i % 2 == 0 else -38.0) + _rng.randf_range(-3.5, 3.5)
		_kit(g_mid, "MidTree%d" % n, kinds[n % kinds.size()],
			Vector3(x, -3.4, z),
			_rng.randf_range(1.3, 2.2), _rng.randf_range(0, TAU),
			"flat", "mat_leaf_mid", "mat_trunk_mid")
		n += 1

	# Seven identical domes in a row read as a fence. Vary all three axes.
	for j in range(7):
		_sph(g_mid, "MidHill%d" % j,
			Vector3(-24.0 + j * 24.0 + _rng.randf_range(-5, 5), -6.0 + _rng.randf_range(-2, 1),
				-46 + _rng.randf_range(-7, 7)),
			Vector3(_rng.randf_range(38, 58), _rng.randf_range(14, 26), _rng.randf_range(20, 30)),
			"mat_hill_mid")


func _near() -> void:
	# NEAR IS DARK. Kit models come lit for a hero shot, so every one of these
	# gets pulled down — otherwise the near band competes with the camp.
	# --- THE INNER TREELINE, z -14 to -20. This is the wall of woods the camp
	# sits against. It is what makes the clearing read as a clearing.
	var inner := ["CommonTree_1", "Pine_2", "TwistedTree_1", "CommonTree_4",
		"Pine_4", "CommonTree_2", "TwistedTree_3", "Pine_1", "CommonTree_5",
		"DeadTree_3", "Pine_3", "CommonTree_3"]
	var n := 0
	for i in range(26):
		var x := -30.0 + i * 6.2 + _rng.randf_range(-2.6, 2.6)
		if _in_prison_gap(x, 9.0):
			continue
		_kit(g_near, "WoodTree%d" % n, inner[n % inner.size()],
			Vector3(x, -1.6, -17.0 + _rng.randf_range(-3.5, 3.0)),
			_rng.randf_range(1.1, 1.9), _rng.randf_range(0, TAU),
			"flat", "mat_leaf_near", "mat_trunk_near")
		n += 1

	# --- THE EDGE OF THE CLEARING, z -9. Fewer, bigger, and deliberately spaced
	# so they frame the camp rather than curtain it off. These are the trunks the
	# players will actually read as "we are in a wood".
	var edge := [
		["NearTree0", "CommonTree_3", -8.0, 1.05],
		["NearTree1", "TwistedTree_2", 27.0, 0.40],
		["NearTree2", "CommonTree_1", 40.0, 1.20],
		["NearTree3", "Pine_2", 70.0, 1.15],
		["NearTree4", "TwistedTree_3", 82.0, 0.36],
		["NearTree5", "CommonTree_4", 98.0, 1.10],
		["NearTree6", "DeadTree_3", 112.0, 0.70],
		["NearTree7", "Pine_4", 14.0, 1.00],
	]
	for t in edge:
		if _in_chasm(float(t[2]), 4.0):
			continue
		_kit(g_near, t[0], t[1],
			Vector3(t[2], _step_y(float(t[2])) - 1.2, -9.4 + _rng.randf_range(-1.4, 1.4)),
			t[3], _rng.randf_range(0, TAU), "flat", "mat_leaf_near", "mat_trunk_near")

	# --- UNDERGROWTH. A forest floor is not mown grass.
	var under := ["Bush_Common", "Plant_1_Big", "Fern_1", "Plant_7_Big",
		"Grass_Wispy_Tall", "Bush_Common", "Fern_1", "Plant_1_Big"]
	for i in range(24):
		var ux := -16.0 + i * 6.1 + _rng.randf_range(-2.6, 2.6)
		if _in_chasm(ux, 2.0):
			continue
		_kit(g_near, "Under%d" % i, under[i % under.size()],
			Vector3(ux, _step_y(ux) - 0.95, -8.6 + _rng.randf_range(-3.4, 1.6)),
			_rng.randf_range(0.9, 1.8), _rng.randf_range(0, TAU),
			"flat", "mat_leaf_near", "mat_trunk_near")

	_kit(g_near, "NearRock0", "Rock_Medium_1", Vector3(38.0, -1.0, -8.4), 1.3, 0.4, "dark")
	_kit(g_near, "NearRock1", "Rock_Medium_2", Vector3(90.0, 3.0, -8.0), 1.1, 2.6, "dark")
	_kit(g_near, "NearRock2", "Rock_Medium_3", Vector3(8.0, -1.0, -11.0), 1.2, 1.7, "dark")
	_kit(g_near, "NearRock3", "Rock_Medium_1", Vector3(118.0, 3.0, -8.6), 1.25, 1.1, "dark")

	# Tufts standing on the seam between path and grass, dark, so the eye reads
	# an edge that grew rather than an edge that was drawn.
	var tufts := ["Grass_Common_Tall", "Grass_Common_Short", "Grass_Wispy_Tall"]
	for j in range(19):
		var vx := -12.0 + j * 8.1 + _rng.randf_range(-2.4, 2.4)
		if _in_chasm(vx, 1.6):
			continue
		_kit(g_near, "Verge%d" % j, tufts[j % 3],
			Vector3(vx, _step_y(vx) - 0.75, -4.4 + _rng.randf_range(-1.0, 0.8)),
			_rng.randf_range(0.55, 0.95), _rng.randf_range(0, TAU),
			"flat", "mat_leaf_near", "mat_trunk_near")

	# Debris along the shoulder of the path — real rock shapes, not blocks.
	var rocks := ["Pebble_Square_2", "Pebble_Round_1", "Pebble_Square_4", "Pebble_Round_3"]
	for j in range(15):
		var x3 := -8.0 + j * 9.2 + _rng.randf_range(-2.5, 2.5)
		if _in_chasm(x3, 1.6):
			continue
		_kit(g_near, "Debris%d" % j, rocks[j % 4],
			Vector3(x3, _step_y(x3) - 0.55, -6.2 + _rng.randf_range(-1.5, 1.5)),
			_rng.randf_range(3.2, 5.6), _rng.randf_range(0, TAU), "dark")


## Everything here is theirs and they do not recognise any of it.
##
## SESSION #3: the camp is now kit models wherever a kit model exists. What is
## still hand-built is listed at the bottom of this function, with the reason.
func _camp() -> void:
	# --- [structure] the tent. Survival Pack. ---
	var lt := _node(g_camp, "LeanTo", Vector3(13, 0, -3.2))
	_kit(lt, "Tent", "survival/Tent", Vector3(0, -0.15, 0), 0.24, -0.30, "prop")
	_kit(lt, "TentCrate", "props/Crate_Wooden", Vector3(3.1, 0.0, 1.2), 0.68, 0.5, "prop")
	_kit(lt, "Overgrowth", "Grass_Common_Short", Vector3(2.2, -0.9, -0.9), 1.0, 0.9,
		"flat", "mat_leaf_near", "mat_trunk_near")

	# --- [obj-02] the fire ring. ONE SIDE SITS CLOSER. That is the whole bark. ---
	# The bonfire model ships LIT. Theirs is cold — that is the object. So the
	# flame surface gets repainted to ash and the geometry stays.
	var fr := _node(g_camp, "FireRing_obj02", Vector3(20, 0, 0))
	var ring := ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3", "Rock_Medium_2"]
	for i in range(9):
		var a := TAU * i / 9.0
		var r := 1.15 + (0.42 if cos(a) > 0.0 else 0.0)
		_kit(fr, "Stone%d" % i, ring[i % 4],
			Vector3(cos(a) * r, -0.05, sin(a) * r * 0.7),
			_rng.randf_range(0.15, 0.21), a + _rng.randf_range(-0.4, 0.4))
		# LIT. The flame surface keeps its own colour, and campfire.gd animates it.
	_kit(fr, "Bonfire", "survival/Bonfire", Vector3(0, -0.04, 0), 0.30, 0.6, "flame")
	var firelight := OmniLight3D.new()
	firelight.position = Vector3(0, 0.75, 0)
	firelight.light_color = Color(1.0, 0.66, 0.32)
	firelight.light_energy = 2.6
	firelight.omni_range = 17.0
	firelight.omni_attenuation = 1.4
	firelight.shadow_enabled = true
	fr.add_child(firelight)
	firelight.name = "FireLight"
	_own(firelight)
	fr.set_script(CampfireScript)
	_kit(fr, "LogSpare", "survival/Wood Log", Vector3(2.1, 0.0, 1.0), 0.26, 1.2, "prop")
	_kit(fr, "CookPot", "survival/Pot", Vector3(-1.8, 0.0, 0.8), 0.30, 2.4, "prop")

	# --- [obj-01] two cups, one on its side ---
	#
	# These were built as set dressing at scale 1.9 and they were fine as set
	# dressing. They are now a STORY BEAT — she looks at the upright one and
	# knows, without knowing why, that it is hers — and at 1.9 each mug is about
	# ten pixels tall in a 1600x900 gameplay frame (art/play_cups.png, first
	# pass). A beat the player cannot see is not a beat.
	#
	# So: bigger, and forward. 3.4 reads as a camp tankard rather than an
	# espresso cup, and z 1.4 brings them off the fire's glare and nearer the
	# camera, where near-plane perspective does the rest. Realism loses to
	# legibility every time an object has a line of dialogue attached to it.
	var cu := _node(g_camp, "Cups_obj01", Vector3(24.2, 0, 1.4))
	_kit(cu, "MugWhole", "props/Mug", Vector3(-0.62, 0.0, 0.18), 3.4, 0.4, "prop")
	var tipped := _kit(cu, "MugTipped", "props/Mug", Vector3(0.74, 0.26, -0.16), 3.4, 2.1, "prop")
	tipped.rotation.z = PI * 0.5

	# --- [obj-08] the dry well — SADNESS ---
	# No kit in any of the four has a well. The collar stays hand-built; the
	# bucket and rope on the rim are kit.
	var wl := _node(g_camp, "DryWell_obj08", Vector3(34, 0, 0))
	# A WELL, THIRD ATTEMPT. The first was a black drum standing on the rim (a
	# lid). The second recessed the shaft under the collar's own cap (no hole at
	# all). The third drew the collar double-sided — and CULL_DISABLED paints the
	# INSIDE with the same pale stone the outside has, lit by the same sun, so it
	# came out a brightly-lit basin. A paddling pool.
	#
	# The inside of a hole is not the outside of a wall. It needs its OWN mesh
	# and its OWN dark material, culled the other way round so only its interior
	# face draws. And the proportions have to be tall and narrow: 2.6 m across
	# and barely proud of the ground is a bathtub, not a well head.
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 1.0
	# 12 facets, not 24. A perfectly round collar reads as moulded concrete; a
	# faceted one reads as cut stone, and it matches the low-poly kit around it.
	tube.radial_segments = 12
	tube.cap_top = false
	tube.cap_bottom = false

	var stone_ring := StandardMaterial3D.new()
	stone_ring.resource_name = "mat_well_stone"
	stone_ring.albedo_color = Color(0.30, 0.285, 0.255)   # darker than the path
	stone_ring.roughness = 1.0
	M["mat_well_stone"] = stone_ring

	var throat := StandardMaterial3D.new()
	throat.resource_name = "mat_well_throat"
	throat.albedo_color = Color(0.055, 0.052, 0.048)
	throat.roughness = 1.0
	throat.cull_mode = BaseMaterial3D.CULL_FRONT          # draw only the INSIDE
	M["mat_well_throat"] = throat

	var body := _blocker(wl, "Rim", Vector3(0, 0.15, 0), Vector3(1.7, 1.9, 1.7))
	# outer wall — stands 0.95 proud of the ground, 1.5 m across
	_prim(body, "OuterWall", tube, Vector3(0, -0.15, 0), Vector3(1.50, 1.90, 1.50), "mat_well_stone")
	# the throat: its own mesh, its own dark, culled inside-out, running down
	_prim(wl, "Throat", tube, Vector3(0, -1.05, 0), Vector3(1.30, 4.0, 1.30), "mat_well_throat")
	_cyl(wl, "ShaftFloor", Vector3(0, -3.00, 0), Vector3(1.24, 0.12, 1.24), "mat_dark")

	# THE WATER. It starts at the bottom of a dry shaft where you cannot see it,
	# and SADNESS brings it up to the coping. This is the only object in the
	# chapter that rewards a feeling without ever blocking the way — you can
	# walk past the well for the whole game and never know it does anything.
	var water := StandardMaterial3D.new()
	water.resource_name = "mat_well_water"
	water.albedo_color = Color(0.10, 0.17, 0.24)
	water.roughness = 0.08
	water.metallic = 0.65
	M["mat_well_water"] = water
	_cyl(wl, "Water", Vector3(0, -2.80, 0), Vector3(1.26, 0.10, 1.26), "mat_well_water")
	# a course of wider stone at the foot, so the silhouette is not one drum
	_prim(body, "Plinth", tube, Vector3(0, -0.02, 0), Vector3(1.70, 0.42, 1.70), "mat_well_stone")

	# coping: a FLAT ring. The fat torus read as a pool float.
	var coping := TorusMesh.new()
	coping.inner_radius = 0.66
	coping.outer_radius = 0.79
	coping.rings = 12
	coping.ring_segments = 6
	_prim(body, "Coping", coping, Vector3(0, 0.78, 0), Vector3(1.0, 0.42, 1.0), "mat_well_stone")

	# stones on the GROUND at the foot of it, not stuck up the wall like barnacles
	for i in range(5):
		var a2 := TAU * i / 5.0 + 0.35
		_kit(wl, "RimStone%d" % i, ring[i % 4],
			Vector3(cos(a2) * 1.02, -0.08, sin(a2) * 1.02), 0.15, a2)

	# rope coiled ON the coping, on the near side — it was floating over the hole
	_kit(wl, "Rope", "props/Rope_1", Vector3(1.28, -0.02, 1.30), 0.95, 2.2, "prop")
	_kit(wl, "Bucket", "props/Bucket_Wooden_1", Vector3(1.35, 0.0, 0.75), 1.25, 0.8, "prop")

	# --- [obj-06] SOMETHING PINNED UNDER A WEIGHT — LOVE ---
	#
	# I defended this one as "a dressed stone slab IS a box" and I was wrong. The
	# shape was never the problem; the reading was. Canon says the blast tore the
	# camp apart and flung it outward — so this is NOT masonry somebody cut and
	# laid. It is rubble that came down on one of their things. A clean pale cube
	# says quarry. An irregular mass at an angle, half-sunk, with earth shoved up
	# where it landed, says something fell here.
	# IT HAS TO BLOCK. Arinze ruled that only ONE emotion is optional — the well
	# is free, and this one stops you dead. At 1.1 high it stopped nobody: she
	# rises 3.39 and simply hopped it. It is now 3.9 tall, above both of them,
	# and it fills the track. Nothing gets past this without LOVE.
	var sl := _node(g_camp, "HeavySlab_obj06", Vector3(44, 0, 0))

	# EVERYTHING THAT LIFTS goes under "Rock". Everything that STAYS is a
	# sibling of it. LOVE tweens this one node upward, collider and all, and the
	# thing that has been lying under it does not travel up with the rock that
	# was on top of it — which is what happened the first time this was wired.
	var rock := _node(sl, "Rock", Vector3.ZERO)
	_blocker(rock, "Weight", Vector3(0, 1.75, 0), Vector3(3.8, 3.9, 6.0))

	# "prop" tint left it lit for a hero shot: a white boulder, the brightest
	# object in a night level, four times wider than it was tall. It reads as
	# landscape rather than as something that fell. Dark tint, and the
	# proportions follow the collider it is standing in for (3.8 x 3.9).
	var mass := _kit(rock, "Mass", "Rock_Medium_3", Vector3(0.05, 1.05, 0), 1.0, 0.0, "dark")
	mass.scale = Vector3(1.95, 2.35, 1.95)
	mass.rotation = Vector3(0.09, 0.62, -0.05)        # it landed at an angle
	var shard := _kit(rock, "Shard", "Rock_Medium_2", Vector3(-2.35, 0.10, 0.62), 1.0, 0.0, "dark")
	shard.scale = Vector3(0.90, 0.52, 0.80)
	shard.rotation = Vector3(-0.06, 2.35, 0.12)       # a piece broke off on impact
	var shard2 := _kit(rock, "Shard2", "Rock_Medium_1", Vector3(2.55, 0.06, -0.85), 1.0, 0.0, "dark")
	shard2.scale = Vector3(0.74, 0.44, 0.66)
	shard2.rotation = Vector3(0.11, 0.9, -0.08)

	# THE GAP. One edge is propped, and under it is dark. This is the whole tell:
	# a solid block hides nothing, a block with a shadow under it hides something.
	_box(sl, "Gap", Vector3(1.05, 0.13, 0.80), Vector3(1.9, 0.34, 1.15), "mat_dark", false, 0.12)
	_kit(sl, "Prop", "Pebble_Square_2", Vector3(1.62, -0.04, 1.18), 2.6, 0.7, "prop")

	# and a corner of whatever it came down on, just visible in the shadow.
	# CANON PIN: Arinze has not ruled what this is. It is deliberately only a
	# corner, and nothing in the scene names it, so his answer still fits later.
	_box(sl, "Pinned", Vector3(1.30, 0.11, 1.12), Vector3(0.62, 0.17, 0.44), "mat_leather", false, 0.30)

	# earth shoved up around the impact
	for i in range(3):
		var sa := TAU * i / 3.0 + 0.9
		_sph(sl, "Spoil%d" % i, Vector3(cos(sa) * 1.70, -0.42, sin(sa) * 1.45),
			Vector3(1.5, 0.55, 1.2), "mat_pathstone")
	_kit(sl, "Chip0", "Pebble_Round_1",  Vector3(-2.30, -0.06, -0.80), 1.9, 1.9, "prop")
	_kit(sl, "Chip1", "Pebble_Square_4", Vector3(2.10, -0.06, -1.20), 1.7, 0.4, "prop")

	# --- [obj-07] the wall of foliage — ANGER. Nothing is behind it. ---
	var fo := _blocker(g_camp, "Foliage_obj07", Vector3(53, 1.6, 0), Vector3(1.8, 5.2, 5.0))
	for pl in [["Plant0", "Plant_1_Big", Vector3(-0.3, -1.6, 1.5), 1.5, 0.4],
			["Plant1", "Plant_1_Big", Vector3(0.4, -1.6, -1.4), 1.7, 2.3],
			["Plant2", "Plant_1_Big", Vector3(0.0, -0.2, 0.2), 1.3, 4.1],
			["Fern0", "Fern_1", Vector3(-0.2, -1.6, 0.4), 1.4, 1.0],
			["Bush0", "Bush_Common", Vector3(0.2, -0.9, 1.9), 1.4, 0.2],
			["Bush1", "Bush_Common", Vector3(-0.1, -0.9, -1.8), 1.5, 3.0]]:
		_kit(fo, pl[0], pl[1], pl[2], pl[3], pl[4], "flat", "mat_foliage", "mat_wood_dark")

	# --- [obj-03] her boots, on the lip of the cliff — THE THROW ---
	#
	# This used to be a free-standing 4.0 block sitting on flat ground. The
	# terrain now has a real 4.0 cliff at x 61, so the block is gone and the
	# boots sit on the lip of it instead: the first thing you see when you get
	# your head above the edge, and the reason anyone climbs.
	#
	# He rises 2.24. She rises 3.39. The lip is at 4.0. There is no jump, no
	# run-up and no stacking that gets either of them there. The throw is not
	# the clever solution — it is the only solution.
	var bl := _node(g_camp, "BootLedge_obj03", Vector3(63.5, SHELF_TOP, 0))
	_kit(bl, "LipRockA", "Rock_Medium_3", Vector3(-2.4, -0.35, 1.6), 1.30, 0.8, "dark")
	_kit(bl, "LipRockB", "Rock_Medium_1", Vector3(2.2, -0.30, 1.4), 1.15, 2.1, "dark")
	_kit(bl, "LipRockC", "Rock_Medium_2", Vector3(0.4, -0.25, -1.5), 1.35, 4.0, "dark")
	# and a couple clinging to the cliff face below, so the edge is not a cut
	_kit(bl, "FaceRockA", "Rock_Medium_1", Vector3(-2.2, -2.6, 2.2), 1.10, 1.4, "dark")
	_kit(bl, "FaceRockB", "Rock_Medium_3", Vector3(1.6, -3.3, 2.0), 0.95, 3.1, "dark")

	# NO BOOT IN ANY KIT. Hers stay hand-built.
	_cyl(bl, "BootShaftL", Vector3(-0.6, 0.28, 0.4), Vector3(0.26, 0.62, 0.26), "mat_leather")
	_box(bl, "BootFootL",  Vector3(-0.6, 0.05, 0.55), Vector3(0.26, 0.16, 0.50), "mat_leather")
	_cyl(bl, "BootShaftR", Vector3(0.35, 0.03, -0.3), Vector3(0.26, 0.62, 0.26), "mat_leather",
		Vector3(0.0, 0.6, 1.32))
	_box(bl, "BootFootR",  Vector3(0.72, 0.02, -0.18), Vector3(0.26, 0.16, 0.50), "mat_leather", false, 0.6)

	# --- [obj-12] the tally tree. 41 marks. Nobody says what they count. ---
	# The marks are CUT HIGH — 3.2 to 5.2 up a dead trunk, well over both their
	# heads. From the shelf floor you can see that there are marks. You cannot
	# see how many. That is the whole reason the sword beat exists: he plants
	# steel in the rock beside it and she goes up to do the counting.
	#
	# Nobody in the chapter says why they are that high. Whoever cut them was
	# standing on something that is not there any more.
	var tt := _node(g_camp, "TallyTree_obj12", Vector3(76, SHELF_TOP, -2.2))
	_kit(tt, "Trunk", "DeadTree_2", Vector3(0, -1.0, 0), 0.92, 0.0, "dark")
	# 41 IS THE POINT. No kit ships a count.
	for i in range(41):
		_box(tt, "Mark%d" % i,
			Vector3(-0.02 + (i / 14 - 1) * 0.34, 3.2 + (i % 14) * 0.20, 0.62),
			Vector3(0.10, 0.30, 0.10), "mat_chalk")

	# --- [obj-12b] THE COUNTING SHELF — HIS SWORD ---
	#
	# Top at 8.1 world (4.1 above the shelf floor). She rises 3.39 and cannot
	# reach it. He plants the sword in the face at about 5.1 and its step tops
	# out at 5.08 — from there she rises to 8.46 and makes it, and he rises to
	# 7.32 and does not. Her legs, his steel, and only she ever reads the count.
	var cs := _node(g_camp, "CountShelf", Vector3(81.0, SHELF_TOP, -1.4))
	_blocker(cs, "Shelf", Vector3(0, 2.05, 0), Vector3(4.6, 4.1, 5.2))
	_kit(cs, "ShelfRockA", "Rock_Medium_3", Vector3(-0.1, 1.5, 1.2), 2.05, 0.5, "dark")
	_kit(cs, "ShelfRockB", "Rock_Medium_1", Vector3(1.5, 0.9, 0.9), 1.90, 2.6, "dark")
	_kit(cs, "ShelfRockC", "Rock_Medium_2", Vector3(0.2, 2.6, -1.1), 2.10, 4.3, "dark")
	_box(cs, "ShelfTop", Vector3(0, 3.95, 0), Vector3(4.2, 0.4, 4.6), "mat_rock", false, 0.05)

	# --- [obj-04] THE BEDROLLS. The distance between them IS the beat. ---
	# No bedroll in any of the four kits. Hand-built stays.
	var br := _node(g_camp, "Bedrolls_obj04", Vector3(86.3, SHELF_TOP, 0))
	_cap(br, "His",  Vector3(-2.3, 0.14, 0.9),  Vector3(0.55, 1.30, 0.55), "mat_bedroll_a",
		Vector3(0, 0.04, PI * 0.5))
	_cap(br, "Hers", Vector3(2.3, 0.14, -0.6),  Vector3(0.55, 1.30, 0.55), "mat_bedroll_b",
		Vector3(0, -0.03, PI * 0.5))
	_kit(br, "PackHis", "survival/Backpack", Vector3(-3.8, 0.30, 1.1), 0.17, 0.9, "prop")
	_kit(br, "BarrelSpare", "props/Barrel", Vector3(4.4, 0.0, 1.5), 0.85, 0.6, "prop")

	# --- smoke on the horizon: Chapter 2 is that way ---
	# No smoke model anywhere. Spheres stay.
	var sk := _node(g_camp, "SmokeCh2", Vector3(104, 0, -40))
	for i in range(6):
		var sc := 1.0 + i * 0.55
		_sph(sk, "Puff%d" % i, Vector3(i * 1.2, 6.0 + i * 3.2, 0),
			Vector3(sc * 2.4, sc * 2.1, sc * 2.1), "mat_smoke")


func _fore() -> void:
	# FOREGROUND = SHAPE ONLY, AND IT LIVES AT THE BOTTOM OF THE FRAME.
	#
	# This band has now broken the picture twice, in two different ways, and
	# both failures had the same root: it was authored against a camera that
	# never moved. The hero stills were all shot at x 20, y 2.6. The play camera
	# travels the whole chapter AND climbs four units onto the shelf, and at
	# 4.6 units in front of the play plane anything tall enough to see is also
	# tall enough to fill the screen. At the cliff it covered about 85% of the
	# frame and hid one of the two players completely.
	#
	# So the three big "bare trunk crossing the screen" trees are GONE. They are
	# a lovely effect and they are not worth a level you cannot see. What is
	# left is low: shapes that break the bottom edge and nothing more. Depth in
	# this scene is already carried by six real depth bands and the fog — the
	# foreground was the least of it and the most expensive.
	var shapes := ["Bush_Common", "Grass_Wispy_Tall", "Fern_1",
		"Grass_Common_Tall", "Bush_Common", "Plant_1_Big", "Fern_1",
		"Grass_Wispy_Tall", "Bush_Common", "Grass_Common_Tall"]
	var lanes := [-5.0, 4.0, 16.0, 28.5, 39.0, 48.5, 58.5, 70.5, 86.0, 118.0]
	for i in range(lanes.size()):
		var lx: float = lanes[i]
		_kit(g_fore, "Silhouette%d" % i, shapes[i % shapes.size()],
			Vector3(lx, _step_y(lx) - 1.9 + _rng.randf_range(-0.2, 0.15), 4.6),
			_rng.randf_range(0.85, 1.25), _rng.randf_range(0, TAU), "solid")

	_box(g_fore, "FrontBankLow",   Vector3(13.5, -3.00, 5.9), Vector3(95, 3.0, 3.2), "mat_verge_dark")
	_box(g_fore, "FrontBankShelf", Vector3(76.5,  1.00, 5.9), Vector3(31, 3.0, 3.2), "mat_verge_dark")
	_box(g_fore, "FrontBankFar",   Vector3(127,   1.00, 5.9), Vector3(30, 3.0, 3.2), "mat_verge_dark")

	# THE WAGON — Medieval Village kit, replacing the wheel I built from a torus
	# and seven boxes. Painted to silhouette like everything else this close.
	_kit(g_fore, "Wagon", "village/Prop_Wagon", Vector3(31, -2.6, 4.6), 1.5,
		0.42, "solid")

	# --- THE GATEPOSTS, x 128. Dressing only: the thing that actually moves is
	# built by chapter1_level.gd, because the memory gate is gameplay and the
	# gameplay lives in the level script, not in the set.
	var gp := _node(g_camp, "Gateposts", Vector3(128, SHELF_TOP, 0))
	for sgn in [-1.0, 1.0]:
		var nm := "L" if sgn < 0.0 else "R"
		_box(gp, "Post" + nm, Vector3(0, 2.9, sgn * 3.4), Vector3(1.6, 5.8, 1.6), "mat_prison_dark")
		_box(gp, "Rib" + nm,  Vector3(0.95, 2.9, sgn * 3.4), Vector3(0.5, 5.2, 1.1), "mat_prison_rib")
		_box(gp, "Cap" + nm,  Vector3(0, 6.0, sgn * 3.4), Vector3(2.2, 0.7, 2.2), "mat_prison_rib")
		# 1.4 put a boulder the size of a car in the near foreground, directly
		# over the two players as they walk up to the gate. These are footings.
		_kit(gp, "PostFoot" + nm, "Rock_Medium_2", Vector3(0, -0.25, sgn * 4.4), 0.75,
			_rng.randf_range(0, TAU), "dark")
	_box(gp, "Lintel",    Vector3(0, 6.5, 0), Vector3(1.4, 0.9, 9.2), "mat_prison_rib")
	_box(gp, "LintelCap", Vector3(0, 7.1, 0), Vector3(2.0, 0.4, 8.4), "mat_prison_lid")


func _camera() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(20, 3.2, 11.0)
	cam.rotation_degrees = Vector3(-6, 0, 0)
	cam.fov = 52.0
	cam.current = true
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true
	ca.dof_blur_far_distance = 24.0
	ca.dof_blur_far_transition = 26.0
	ca.dof_blur_amount = 0.07
	cam.attributes = ca
	add_child(cam)
	cam.name = "Camera3D"
	_own(cam)
