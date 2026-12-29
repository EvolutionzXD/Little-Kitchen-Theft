shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.014, 0.022, 0.055);
uniform vec3 mid_sky_color : source_color = vec3(0.030, 0.044, 0.095);
uniform vec3 horizon_color : source_color = vec3(0.075, 0.088, 0.125);
uniform vec3 ground_color : source_color = vec3(0.020, 0.022, 0.028);
uniform vec3 moon_dir = vec3(0.42, 0.62, -0.66);
uniform vec3 moon_color : source_color = vec3(0.95, 0.96, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	float n = hash21(p);
	return vec2(n, hash21(p + n * 17.3));
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	// 2-octave fast FBM (2x lighter on laptop GPUs with virtually identical soft night clouds)
	float v = 0.5 * value_noise(p);
	v += 0.25 * value_noise(p * 2.05);
	return v * 1.28;
}

float star_layer(vec2 uv, float density, float size_scale, float time_speed, float t_now) {
	vec2 gv = fract(uv * density) - 0.5;
	vec2 id = floor(uv * density);
	vec2 rnd = hash22(id);
	if (rnd.x < 0.72) {
		return 0.0;
	}
	vec2 offset = (rnd - 0.5) * 0.65;
	float dist = length(gv - offset);
	float twinkle = 0.55 + 0.45 * sin(t_now * (time_speed + rnd.y * 3.2) + rnd.x * 62.83);
	float core = smoothstep(size_scale, size_scale * 0.12, dist);
	float glow = exp(-dist * (7.5 / max(size_scale, 0.05))) * 0.45;
	return (core + glow) * twinkle;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;

	vec3 col;
	if (y >= 0.0) {
		float t1 = smoothstep(0.0, 0.30, y);
		float t2 = smoothstep(0.22, 0.85, y);
		col = mix(horizon_color, mid_sky_color, t1);
		col = mix(col, zenith_color, t2);

		// Subtle luminous Milky Way / atmospheric starlight band (avoid pow(negative, 2.0) NaN in OpenGL!)
		float band_d = (d.x * 0.72 + d.z * 0.68 - 0.12) * 3.2;
		float band = exp(-(band_d * band_d)) * smoothstep(0.10, 0.50, y);
		col += vec3(0.045, 0.062, 0.115) * band;

		// Soft drifting night clouds (FBM)
		vec2 cloud_uv = d.xz / (y + 0.28) * 1.15;
		float c_n = fbm(cloud_uv + vec2(TIME * 0.012, -TIME * 0.008));
		float cloud_mask = smoothstep(0.46, 0.82, c_n) * smoothstep(0.03, 0.25, y) * (1.0 - smoothstep(0.60, 0.96, y));
		col = mix(col, vec3(0.11, 0.13, 0.19), cloud_mask * 0.34);

		// 3 layers of crisp circular glowing twinkling stars (like fireflies in the night sky!)
		vec2 sky_uv = d.xz / (y + 0.32);
		float fade = smoothstep(0.05, 0.28, y) * (1.0 - cloud_mask * 0.65);
		float s1 = star_layer(sky_uv + vec2(1.3, 2.7), 22.0, 0.11, 1.8, TIME);
		float s2 = star_layer(sky_uv + vec2(7.1, 4.9), 42.0, 0.08, 2.6, TIME);
		float s3 = star_layer(sky_uv + vec2(13.4, 9.2), 75.0, 0.06, 3.4, TIME);
		col += vec3(1.0, 0.96, 0.84) * s1 * 1.25 * fade;
		col += vec3(0.82, 0.90, 1.0) * s2 * 0.90 * fade;
		col += vec3(0.95, 0.88, 0.72) * s3 * 0.55 * fade;

		// Bright luminous full moon with soft silvery-blue halo & subtle craters (guard pow base > 0 for OpenGL!)
		vec3 mdir = normalize(moon_dir);
		float m_dot = max(dot(d, mdir), 0.0001);
		float halo_wide = pow(m_dot, 10.0) * 0.24;
		float halo_tight = pow(m_dot, 64.0) * 0.45;
		float disc = smoothstep(0.9960, 0.9978, m_dot);
		float crater = disc > 0.001 ? fbm(d.xz * 28.0) * 0.16 : 0.0;
		col += vec3(0.72, 0.82, 0.98) * halo_wide;
		col += moon_color * halo_tight;
		col = mix(col, moon_color * (1.28 - crater), disc);
	} else {
		col = mix(horizon_color, ground_color, smoothstep(0.0, -0.35, y));
	}

	COLOR = clamp(col, vec3(0.0), vec3(1.5));
}
