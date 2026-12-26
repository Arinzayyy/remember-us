shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// BAND PAINT.
//
// Every Quaternius model exports with ALPHA-SCISSOR transparency — leaves and
// grass are cut-out cards. So you cannot just throw the texture away to repaint
// a model: the cards become solid rectangles. And you cannot keep the texture
// either, because albedo_color MULTIPLIES it, so an autumn-red bush stays red
// no matter what colour you ask for.
//
// This takes the ALPHA from the texture and the COLOUR from the uniform. Shape
// survives; the palette is yours. Change `tint` on any node in the inspector.

uniform sampler2D cut : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.2, 0.3, 0.2, 1.0);

void fragment() {
	if (texture(cut, UV).a < 0.5) {
		discard;
	}
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
