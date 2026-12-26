shader_type spatial;
render_mode specular_schlick_ggx;

// Wet Ink-Washed Obsidian Stone Shader for Limbo monoliths, steps, arch & walls:
// - Zero cheap yellow borders; uses subtle stone grain + wet glossy ink-stained base
//   near water level + delicate cool pale-silver Fresnel edge rim blending into mist.

uniform float water_level_y = 0.0;
uniform float interact_glow = 0.0; // > 0 on the carved pushable monolith

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Subtle procedural dark stone grain
	float g = noise2(v_world_pos.xz * 4.5 + v_world_pos.y * 3.1) * 0.65 + noise2(v_world_pos.xy * 11.0) * 0.35;
	// Wetness gradient near ink-water surface (freshly dipped in black ink!)
	float h_above = v_world_pos.y - water_level_y;
	float wetness = 1.0 - smoothstep(0.0, 0.42, h_above);

	vec3 dry_stone = vec3(0.024, 0.026, 0.032) * (0.82 + 0.36 * g);
	vec3 wet_ink = vec3(0.006, 0.007, 0.010);
	ALBEDO = mix(dry_stone, wet_ink, wetness * 0.85);
	ROUGHNESS = mix(0.84 - g * 0.14, 0.12, wetness);
	METALLIC = mix(0.04, 0.35, wetness);
	SPECULAR = mix(0.35, 0.85, wetness);

	// Delicate pale-silver moonlight Fresnel silhouette edge (no neon yellow lines!)
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, 3.6);
	vec3 rim_col = vec3(0.16, 0.19, 0.24) * rim * (0.45 + 0.55 * interact_glow);
	EMISSION = rim_col;
}
