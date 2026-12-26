shader_type sky;

// NIGHT SKY — gradient, stars, moon. No clouds, by request.
//
// Godot's ProceduralSkyMaterial has no stars, so this replaces it entirely.
// Stars are placed by hashing the view direction into cells: each cell either
// holds a star or does not, at a random offset inside itself. That gives an
// even-but-not-gridded field for free, with no texture and no geometry.

uniform vec4 zenith    : source_color = vec4(0.020, 0.030, 0.075, 1.0);
uniform vec4 horizon   : source_color = vec4(0.075, 0.105, 0.170, 1.0);
uniform vec4 ground    : source_color = vec4(0.030, 0.038, 0.055, 1.0);

uniform float star_scale     = 300.0;   // cells across the sky — higher = more stars
uniform float star_amount : hint_range(0.0, 1.0) = 0.055;
uniform float star_size      = 0.16;
uniform float star_bright    = 1.9;
uniform vec4  star_color : source_color = vec4(0.92, 0.95, 1.0, 1.0);
uniform float twinkle : hint_range(0.0, 1.0) = 0.45;

uniform vec3  moon_dir = vec3(0.42, 0.55, -0.72);
uniform float moon_size : hint_range(0.9, 1.0) = 0.9975;
uniform vec4  moon_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform float moon_glow  = 0.30;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

void sky() {
	vec3 d = normalize(EYEDIR);

	// --- the gradient. Deepest overhead, opening up toward the horizon.
	float up = max(d.y, 0.0);
	vec3 col = mix(horizon.rgb, zenith.rgb, pow(up, 0.55));
	col = mix(col, ground.rgb, smoothstep(0.0, -0.18, d.y));

	// --- stars
	//
	// FIRST ATTEMPT SAMPLED 3D CELLS and almost nothing showed up: a ray passes
	// within a star's radius of a 3D cell centre roughly 0.05% of the time, so a
	// sky that should have held thousands held about twenty. Stars are a 2D
	// phenomenon from where you are standing — so the direction gets flattened to
	// a spherical UV first, and the cells are laid out on THAT.
	vec2 uv = vec2(atan(d.z, d.x) * 0.15915, asin(clamp(d.y, -1.0, 1.0)) * 0.31831);
	uv = uv + 0.5;
	// cells shrink toward the pole or every star piles up overhead
	float lat = max(cos(asin(clamp(d.y, -1.0, 1.0))), 0.18);
	vec2 sp   = vec2(uv.x * star_scale * lat, uv.y * star_scale * 0.5);
	vec2 cell = floor(sp);
	vec2 fr   = fract(sp) - 0.5;
	vec2 r    = hash22(cell);
	vec2 r2   = hash22(cell + 71.3);

	float present = step(1.0 - star_amount, r2.x);
	float dist = length(fr - (r - 0.5) * 0.62);
	float s = present * smoothstep(star_size, 0.0, dist);
	// magnitudes, or every star is the same star
	// most stars faint, a few bright — a uniform field reads as polka dots
	s *= mix(0.12, 1.0, pow(r2.y, 3.0));
	s *= 1.0 - twinkle + twinkle * (0.5 + 0.5 * sin(TIME * (1.2 + r.y * 3.4) + r.x * 40.0));
	// nothing survives the haze right on the horizon
	s *= smoothstep(-0.02, 0.26, d.y);
	col += star_color.rgb * s * star_bright;

	// --- the moon, and the halo it throws
	vec3 md = normalize(moon_dir);
	float md_dot = dot(d, md);
	float disc = smoothstep(moon_size, moon_size + 0.0009, md_dot);
	float halo = pow(max(md_dot, 0.0), 220.0) * moon_glow;
	col += moon_color.rgb * (disc * 3.2 + halo);

	COLOR = col;
}
