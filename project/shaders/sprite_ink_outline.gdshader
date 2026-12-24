shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

// Inward Ink Outline Shader for Paper-3D Sprite3D characters (Mouse & Chef):
// Eats 1.5-2.0px INWARD from the transparent alpha boundary and paints solid dark ink,
// completely devouring any white cutout fringe without bloating the silhouette or hurting black lines!

uniform sampler2D sprite_tex : source_color, filter_linear;
uniform vec4 modulate_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(0.05, 0.035, 0.025, 1.0);
uniform float inward_px : hint_range(0.5, 4.0) = 1.85;
uniform float alpha_cutoff : hint_range(0.05, 0.9) = 0.35;
uniform float edge_alpha_threshold : hint_range(0.5, 0.99) = 0.90;

void vertex() {
	// Y-axis fixed billboard matching Sprite3D BILLBOARD_FIXED_Y
	vec3 cam_right = vec3(VIEW_MATRIX[0][0], 0.0, VIEW_MATRIX[2][0]);
	float rlen = length(cam_right);
	if (rlen > 0.0001) {
		cam_right /= rlen;
	} else {
		cam_right = vec3(1.0, 0.0, 0.0);
	}
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 fwd = normalize(cross(cam_right, up));
	vec3 scale_v = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	mat4 bb = mat4(
		vec4(cam_right * scale_v.x, 0.0),
		vec4(up * scale_v.y, 0.0),
		vec4(fwd * scale_v.z, 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}

void fragment() {
	vec4 tex = texture(sprite_tex, UV);
	if (tex.a < alpha_cutoff) {
		discard;
	}

	vec2 px = inward_px / vec2(textureSize(sprite_tex, 0));
	float min_a = tex.a;
	min_a = min(min_a, texture(sprite_tex, UV + vec2( px.x,  0.0)).a);
	min_a = min(min_a, texture(sprite_tex, UV + vec2(-px.x,  0.0)).a);
	min_a = min(min_a, texture(sprite_tex, UV + vec2( 0.0,  px.y)).a);
	min_a = min(min_a, texture(sprite_tex, UV + vec2( 0.0, -px.y)).a);
	min_a = min(min_a, texture(sprite_tex, UV + vec2( px.x,  px.y) * 0.707).a);
	min_a = min(min_a, texture(sprite_tex, UV + vec2(-px.x,  px.y) * 0.707).a);
	min_a = min(min_a, texture(sprite_tex, UV + vec2( px.x, -px.y) * 0.707).a);
	min_a = min(min_a, texture(sprite_tex, UV + vec2(-px.x, -px.y) * 0.707).a);

	// Inside the inward 1.5-2px border band -> replace any white fringe with crisp dark ink!
	float is_inward_edge = 1.0 - smoothstep(edge_alpha_threshold - 0.18, edge_alpha_threshold, min_a);
	vec3 base_col = tex.rgb * modulate_color.rgb;
	vec3 ink_col = outline_color.rgb * modulate_color.rgb;
	ALBEDO = mix(base_col, ink_col, is_inward_edge);
	ALPHA = modulate_color.a;
}
