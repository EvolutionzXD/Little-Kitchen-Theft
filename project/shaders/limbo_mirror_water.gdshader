shader_type spatial;
render_mode specular_schlick_ggx;

// Rain-Wet Parisian Cobblestone Street + Mirror Puddle Shader (Warm Parisian Noir):
// - Blends hand-inked Parisian cobblestone texture with glossy dark rain puddles
// - Puddles reflect the golden Light Orb & car headlights and ripple when stepped on!

uniform sampler2D road_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float road_uv_scale = 0.34;
uniform vec4 ripples[8]; // .xy = world (x, z), .z = age (seconds), .w = strength
uniform vec3 orb_pos = vec3(0.0, 1.5, -5.0);
uniform float orb_intensity = 0.0;
uniform vec3 car_pos = vec3(46.0, 2.7, -109.0);
uniform float car_intensity = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	v += 0.62 * vnoise(p);
	v += 0.38 * vnoise(p * 2.13 + vec2(1.7, 3.2));
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	vec3 cobble = texture(road_tex, p * road_uv_scale).rgb;

	// Organic rain-puddle patches across the midnight Parisian street
	float puddle = smoothstep(0.36, 0.68, fbm2(p * 0.24 + vec2(3.1, 7.4)));

	float dh_dx = 0.0;
	float dh_dz = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 rp = ripples[i];
		float strength = rp.w;
		if (strength <= 0.001) {
			continue;
		}
		float age = rp.z;
		if (age < 0.0 || age > 2.4) {
			continue;
		}
		vec2 dvec = p - rp.xy;
		float dist = length(dvec);
		if (dist < 0.001 || dist > 4.2) {
			continue;
		}
		float wave_front = age * 2.1;
		float delta_r = dist - wave_front;
		float ring_env = exp(-delta_r * delta_r * 5.0);
		float decay = exp(-age * 1.45) * exp(-dist * 0.45);
		float slope = cos(delta_r * 15.0) * ring_env * decay * strength * 0.18 * (0.35 + 0.65 * puddle);
		vec2 dir = dvec / dist;
		dh_dx += dir.x * slope;
		dh_dz += dir.y * slope;
	}

	vec3 n_world = normalize(vec3(-dh_dx, 1.0, -dh_dz));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// Damp warm-espresso cobblestones vs. glossy dark rain puddles
	vec3 wet_cobble = cobble * vec3(0.46, 0.41, 0.35);
	vec3 puddle_col = cobble * vec3(0.14, 0.12, 0.10);
	ALBEDO = mix(wet_cobble, puddle_col, puddle * 0.82);
	ROUGHNESS = mix(0.34, 0.038, puddle);
	METALLIC = mix(0.08, 0.72, puddle);
	SPECULAR = mix(0.55, 0.96, puddle);

	// Warm Parisian Noir puddle reflections of Light Orb & Car Headlights!
	vec3 view_dir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	vec3 refl_dir = reflect(view_dir, n_world);
	float ndotv = clamp(dot(n_world, -view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.8);

	vec3 mirror_emit = vec3(0.022, 0.017, 0.012) * fresnel * (0.35 + 0.65 * puddle);

	if (orb_intensity > 0.001) {
		vec3 to_orb = orb_pos - v_world_pos;
		float proj = max(dot(to_orb, refl_dir), 0.0);
		float perp_d = length(to_orb - refl_dir * proj);
		float dist_att = 1.0 / (1.0 + length(to_orb) * 0.11);
		float core_refl = exp(-perp_d * perp_d * 10.5) * 1.45;
		float halo_refl = exp(-perp_d * perp_d * 1.3) * 0.28;
		float wave_shimmer = (abs(dh_dx) + abs(dh_dz)) * exp(-perp_d * 0.9) * 1.2;
		mirror_emit += vec3(1.0, 0.86, 0.54) * (core_refl + halo_refl + wave_shimmer) * dist_att * orb_intensity * (0.25 + 0.75 * puddle) * (0.40 + 0.60 * fresnel);
	}

	if (car_intensity > 0.001) {
		vec3 to_car = car_pos - v_world_pos;
		float cproj = max(dot(to_car, refl_dir), 0.0);
		float cperp = length(to_car - refl_dir * cproj);
		float catt = 1.0 / (1.0 + length(to_car) * 0.055);
		float crefl = exp(-cperp * cperp * 0.55) * 1.25;
		mirror_emit += vec3(1.0, 0.92, 0.74) * crefl * catt * car_intensity * (0.35 + 0.65 * puddle) * (0.45 + 0.55 * fresnel);
	}

	EMISSION = mirror_emit;
}
