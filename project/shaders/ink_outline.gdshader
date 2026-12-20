shader_type spatial;
render_mode cull_front, unshaded;

uniform vec4 outline_color : source_color = vec4(0.06, 0.04, 0.025, 1.0);
uniform float outline_width : hint_range(0.002, 0.08) = 0.016;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
