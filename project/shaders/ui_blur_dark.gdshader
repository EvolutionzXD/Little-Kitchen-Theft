shader_type canvas_item;
// Minimalist Frosted Dark Blur Backdrop for Pause / Settings Menu
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_lod : hint_range(0.0, 4.0) = 2.4;
uniform vec4 tint_color : source_color = vec4(0.025, 0.028, 0.036, 0.78);

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 2.2;
	vec4 col = textureLod(screen_texture, SCREEN_UV, blur_lod) * 0.36;
	col += textureLod(screen_texture, SCREEN_UV + vec2( px.x,  0.0), blur_lod) * 0.11;
	col += textureLod(screen_texture, SCREEN_UV + vec2(-px.x,  0.0), blur_lod) * 0.11;
	col += textureLod(screen_texture, SCREEN_UV + vec2( 0.0,  px.y), blur_lod) * 0.11;
	col += textureLod(screen_texture, SCREEN_UV + vec2( 0.0, -px.y), blur_lod) * 0.11;
	col += textureLod(screen_texture, SCREEN_UV + vec2( px.x,  px.y), blur_lod) * 0.05;
	col += textureLod(screen_texture, SCREEN_UV + vec2(-px.x,  px.y), blur_lod) * 0.05;
	col += textureLod(screen_texture, SCREEN_UV + vec2( px.x, -px.y), blur_lod) * 0.05;
	col += textureLod(screen_texture, SCREEN_UV + vec2(-px.x, -px.y), blur_lod) * 0.05;
	// Subtle dark vignette around edges for high text legibility
	vec2 d = SCREEN_UV - vec2(0.5);
	float vig = smoothstep(0.28, 0.85, length(d)) * 0.16;
	vec3 mixed = mix(col.rgb, tint_color.rgb, clamp(tint_color.a + vig, 0.0, 0.96));
	COLOR = vec4(mixed, 1.0);
}
