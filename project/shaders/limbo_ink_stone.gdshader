shader_type spatial;
render_mode specular_schlick_ggx;

// Warm Parisian Ink-Noir Textured Shader for fences, curbs & vintage crates:
// - Samples bespoke Warm Parisian Noir ligne-claire textures (triplanar or UV)
// - Subtle rain-damp sheen near street level + warm cream-amber rim light
// - Paired with dark black ink_outline.gdshader matching Little Kitchen Thief!

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_triplanar = true;
uniform float uv_scale = 0.45;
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

	// Subtle rain-dampness near the wet midnight pavement
	float h_above = v_world_pos.y - water_level_y;
	float wetness = 1.0 - smoothstep(0.0, 0.34, h_above);

	vec3 base_col = tex_col * mix(0.72, 0.96, interact_glow * 0.5);
	ALBEDO = mix(base_col, base_col * 0.52, wetness * 0.65);
	ROUGHNESS = mix(0.78, 0.22, wetness);
	METALLIC = mix(0.04, 0.18, wetness);
	SPECULAR = mix(0.38, 0.78, wetness);

	// Warm Parisian amber-cream rim catch (zero cold sci-fi blue!)
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, 3.4);
	vec3 rim_col = vec3(0.24, 0.18, 0.11) * rim * (0.35 + 0.75 * interact_glow);
	EMISSION = rim_col;
}
