shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.018, 0.026, 0.065);
uniform vec3 mid_sky_color : source_color = vec3(0.045, 0.045, 0.095);
uniform vec3 horizon_color : source_color = vec3(0.14, 0.095, 0.055);
uniform vec3 ground_color : source_color = vec3(0.025, 0.020, 0.015);
uniform vec3 moon_dir = vec3(-0.62, 0.48, -0.62);
uniform vec3 moon_color : source_color = vec3(1.0, 0.88, 0.62);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;

	vec3 col;
	if (y >= 0.0) {
		float t1 = smoothstep(0.0, 0.28, y);
		float t2 = smoothstep(0.22, 0.88, y);
		col = mix(horizon_color, mid_sky_color, t1);
		col = mix(col, zenith_color, t2);

		// Subtle vintage procedural night clouds
		vec2 cloud_uv = d.xz / (y + 0.25) * 1.4;
		float c_wave = sin(cloud_uv.x * 2.1 + TIME * 0.03) * cos(cloud_uv.y * 1.7 - TIME * 0.02);
		float cloud = smoothstep(0.15, 0.85, c_wave * 0.5 + 0.5) * smoothstep(0.02, 0.25, y) * (1.0 - smoothstep(0.55, 0.95, y));
		col = mix(col, horizon_color * 0.95, cloud * 0.22);

		// Twinkling stars high in the night sky
		vec2 star_grid = floor(d.xz / (y + 0.15) * 48.0);
		float s_rnd = hash21(star_grid);
		if (s_rnd > 0.985 && y > 0.16) {
			float twinkle = 0.65 + 0.35 * sin(TIME * (2.0 + s_rnd * 4.0) + s_rnd * 50.0);
			col += vec3(0.95, 0.90, 0.72) * twinkle * smoothstep(0.16, 0.38, y) * 0.85;
		}

		// Warm vintage full moon + soft amber halo
		vec3 mdir = normalize(moon_dir);
		float m_dot = dot(d, mdir);
		float halo = pow(max(m_dot, 0.0), 18.0) * 0.32;
		float disc = smoothstep(0.9965, 0.9982, m_dot);
		col += moon_color * halo;
		col = mix(col, moon_color * 1.25, disc);
	} else {
		col = mix(horizon_color, ground_color, smoothstep(0.0, -0.35, y));
	}

	COLOR = col;
}
