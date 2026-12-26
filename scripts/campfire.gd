extends Node3D
## A FIRE THAT MOVES.
##
## The Survival Pack bonfire is a static mesh with a surface called "Fire". It
## does not animate, so this does: the flame breathes on three sine waves of
## different speeds summed together, which is the cheapest way to get something
## that reads as alive rather than as a loop. One wave is a pulse; three is a
## flicker.
##
## The same signal drives the light, so the whole camp brightens and dims with
## the flame instead of sitting in a constant pool.

const BASE_ENERGY := 2.6
const BASE_EMIT := 2.2

var _flame: MeshInstance3D = null
var _flame_mat: StandardMaterial3D = null
var _light: OmniLight3D = null
var _rest := Vector3.ONE
var _t := 0.0
var _found := false


func _find() -> void:
	_found = true
	var stack: Array = [self]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		if nd is OmniLight3D:
			_light = nd
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
			var mi := nd as MeshInstance3D
			for i in range(mi.mesh.get_surface_count()):
				var src := mi.mesh.surface_get_material(i)
				var ov := mi.get_surface_override_material(i)
				var nm := ""
				if src != null:
					nm = src.resource_name
				if nm == "Fire" or (ov != null and ov.resource_name == "Fire"):
					_flame = mi
					_rest = mi.scale
					var m := StandardMaterial3D.new()
					m.albedo_color = Color(1.0, 0.62, 0.20)
					m.emission_enabled = true
					m.emission = Color(1.0, 0.58, 0.18)
					m.emission_energy_multiplier = BASE_EMIT
					m.roughness = 1.0
					mi.set_surface_override_material(i, m)
					_flame_mat = m
		for c in nd.get_children():
			stack.append(c)


func _process(delta: float) -> void:
	if not _found:
		_find()
	_t += delta

	# three speeds summed — fast crackle, medium breath, slow surge
	var f := 0.62 \
		+ 0.20 * sin(_t * 11.3) \
		+ 0.11 * sin(_t * 19.7 + 1.3) \
		+ 0.07 * sin(_t * 31.1 + 2.9) \
		+ 0.09 * sin(_t * 2.7 + 0.6)

	if _flame != null:
		# it grows and shrinks mostly upward, and leans as it goes
		_flame.scale = Vector3(_rest.x * (0.93 + f * 0.12),
			_rest.y * (0.80 + f * 0.42),
			_rest.z * (0.93 + f * 0.12))
		_flame.rotation.y = sin(_t * 1.9) * 0.22 + sin(_t * 5.3) * 0.06
		_flame.position.y = sin(_t * 6.1) * 0.012
	if _flame_mat != null:
		_flame_mat.emission_energy_multiplier = BASE_EMIT * (0.72 + f * 0.5)
	if _light != null:
		_light.light_energy = BASE_ENERGY * (0.70 + f * 0.52)
		_light.position.x = sin(_t * 7.7) * 0.05
		_light.position.z = cos(_t * 6.3) * 0.05
