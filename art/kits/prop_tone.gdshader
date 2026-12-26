shader_type spatial;
render_mode cull_back, diffuse_burley;

// PROP TONE.
//
// The Fantasy Props and Survival kits are painted far more saturated than the
// Stylized Nature kit that makes up the rest of this level. Dropped in raw they
// read as somebody else's assets sitting on our ground — the asset-flip tell.
//
// Their colour lives in the TEXTURE, not in albedo_color, so tinting the
// material does nothing at all. This samples the texture and pulls saturation
// and value down, which is the only place that decision can actually be made.

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float saturation : hint_range(0.0, 1.0) = 0.40;
uniform float value : hint_range(0.0, 2.0) = 0.80;
uniform vec4 wash : source_color = vec4(0.86, 0.85, 0.80, 1.0);

void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.5) { discard; }
	float luma = dot(t.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 c = mix(vec3(luma), t.rgb, saturation) * value;
	ALBEDO = c * wash.rgb;
	ROUGHNESS = 0.94;
	SPECULAR = 0.15;
}
