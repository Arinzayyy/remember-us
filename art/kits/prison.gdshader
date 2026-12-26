shader_type spatial;
render_mode fog_disabled, diffuse_lambert, specular_disabled;

// THE PRISON.
//
// Two problems this solves that a StandardMaterial3D could not.
//
// 1. FOG. At 85 units the scene's aerial perspective washed this to near-sky
//    value — right for hills, fatal for the one structure on the horizon.
//    `fog_disabled` means the value painted is the value rendered, at any
//    distance. Everything else in the far band still obeys the air; the prison
//    is the one thing out there that doesn't. Which is also true of it.
//
// 2. RELIEF. Flat tone plus a single sun means vertical ribs and recessed
//    panels vanish — the whole face reads as one slab no matter how much
//    geometry is cut into it. So the shading is keyed to FACE DIRECTION
//    instead of to the light: fronts mid, sides stepped down, tops lifted.
//    That is how architectural elevations have been drawn by hand forever,
//    and it is what makes the ribbing read at any distance.

uniform vec4 tone : source_color = vec4(0.20, 0.22, 0.28, 1.0);
uniform float side_drop : hint_range(0.0, 1.0) = 0.34;   // how dark the returns go
uniform float top_lift  : hint_range(0.0, 2.0) = 0.62;   // how bright upward faces sit
uniform float base_y = -6.0;                              // vertical gradient anchors
uniform float crown_y = 58.0;
uniform float gradient : hint_range(0.0, 1.0) = 0.42;
uniform vec4 crown_tint : source_color = vec4(0.62, 0.68, 0.86, 1.0);

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float up    = max(n.y, 0.0);
	float side  = abs(n.x);
	float shade = 1.0 + up * top_lift - side * side_drop;

	// Tall things read as tall when they lighten toward the top. This is the
	// oldest trick in matte painting and it costs one varying.
	float h = clamp((world_y - base_y) / (crown_y - base_y), 0.0, 1.0);
	vec3 c = mix(tone.rgb, tone.rgb * crown_tint.rgb * 1.55, h * gradient);

	ALBEDO = c * shade;
	ROUGHNESS = 1.0;
}
