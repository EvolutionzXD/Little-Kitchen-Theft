shader_type canvas_item;

// Realistic curved eyelid opening + blurry-to-clear vision shader for Act 0 awakening.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float openness : hint_range(0.0, 1.0) = 0.0;
uniform float blur_amount : hint_range(0.0, 1.0) = 1.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	// 9-tap soft Gaussian-like blur that clears smoothly as eyes focus
	float rad = blur_amount * 9.0;
	vec4 col = texture(screen_texture, uv) * 0.28;
	if (rad > 0.05) {
		col += texture(screen_texture, uv + vec2( rad,  0.0) * px) * 0.12;
		col += texture(screen_texture, uv + vec2(-rad,  0.0) * px) * 0.12;
		col += texture(screen_texture, uv + vec2( 0.0,  rad) * px) * 0.12;
		col += texture(screen_texture, uv + vec2( 0.0, -rad) * px) * 0.12;
		col += texture(screen_texture, uv + vec2( rad * 0.7,  rad * 0.7) * px) * 0.06;
		col += texture(screen_texture, uv + vec2(-rad * 0.7,  rad * 0.7) * px) * 0.06;
		col += texture(screen_texture, uv + vec2( rad * 0.7, -rad * 0.7) * px) * 0.06;
		col += texture(screen_texture, uv + vec2(-rad * 0.7, -rad * 0.7) * px) * 0.06;
	} else {
		col = texture(screen_texture, uv);
	}

	// Curved upper & lower eyelid arch (natural oval eye aperture, NOT flat bars!)
	float dx = uv.x - 0.5;
	float arch = 0.24 * (dx * dx);
	float dy = abs(uv.y - 0.5) + arch;
	float aperture = openness * 0.68;
	float feather = mix(0.04, 0.14, openness);
	float lid_mask = 1.0 - smoothstep(max(aperture - feather, 0.0), aperture + 0.02, dy);

	// Slight warm dark sleepiness tint that brightens as eyes wake up
	vec3 wake_rgb = col.rgb * mix(1.0, 0.35, darkness) * lid_mask;
	COLOR = vec4(wake_rgb, 1.0);
}
