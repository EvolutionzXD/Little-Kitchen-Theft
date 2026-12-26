shader_type spatial;
render_mode specular_schlick_ggx;

// Surreal Liminal Ink-Engraved Stone Shader:
// - Samples bespoke monochrome surreal stone / carved monolith texture cleanly
// - Wet glossy ink-stained base near water level + crisp pale-silver Fresnel rim
// - Paired with ink_outline.gdshader next_pass for razor-sharp 3D graphic outlines!

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_triplanar = true;
uniform float uv_scale = 0.42;
uniform float water_level_y = 0.0;
uniform float interact_glow = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_n;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 sample_triplanar(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 cx = texture(albedo_tex, p.zy * uv_scale).rgb;
	vec3 cy = texture(albedo_tex, p.xz * uv_scale).rgb;
	vec3 cz = texture(albedo_tex, p.xy * uv_scale).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

void fragment() {
	vec3 tex_col = use_triplanar ? sample_triplanar(v_world_pos, v_world_n) : texture(albedo_tex, UV).rgb;

	// Subtle ink-wetness gradient near mirror-ink water surface
	float h_above = v_world_pos.y - water_level_y;
	float wetness = 1.0 - smoothstep(0.0, 0.36, h_above);

	// Keep stark monochrome graphic readability in dark mist
	vec3 stone_col = tex_col * mix(0.42, 0.72, interact_glow * 0.5);
	vec3 wet_col = stone_col * 0.32;
	ALBEDO = mix(stone_col, wet_col, wetness * 0.78);
	ROUGHNESS = mix(0.76, 0.14, wetness);
	METALLIC = mix(0.06, 0.30, wetness);
	SPECULAR = mix(0.42, 0.85, wetness);

	// Subtle self-illumination on pale engraved ink lines so architectural details read clearly in the mist!
	float lum = dot(tex_col, vec3(0.299, 0.587, 0.114));
	float line_pop = smoothstep(0.55, 0.90, lum);
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, 3.2);
	vec3 rim_col = vec3(0.22, 0.25, 0.30) * rim * (0.55 + 0.55 * interact_glow);
	vec3 engraving_emit = vec3(0.32, 0.35, 0.40) * line_pop * (0.28 + 0.55 * interact_glow);
	EMISSION = rim_col + engraving_emit;
}
