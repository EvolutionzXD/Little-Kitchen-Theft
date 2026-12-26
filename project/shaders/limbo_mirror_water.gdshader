shader_type spatial;
render_mode specular_schlick_ggx;

// Dark Limbo Sumi-Ink Mirror Water Shader:
// - Obsidian black liquid ink mirror reflecting lights, orb & car headlights
// - Organic fBM-perturbed ink-blot ripples when walking, landing & pushing monoliths

uniform vec4 ripples[8]; // .xy = world (x, z), .z = age (seconds), .w = strength
uniform vec3 orb_pos = vec3(0.0, 1.5, -5.0);
uniform float orb_intensity = 0.0;
uniform vec3 car_pos = vec3(62.0, 2.7, -109.0);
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
	float dh_dx = 0.0;
	float dh_dz = 0.0;
	float ink_mark = 0.0;

	// Viscous calm ink-pool surface breath
	dh_dx += cos(p.x * 0.95 + TIME * 0.42) * 0.004;
	dh_dz += sin(p.y * 0.88 - TIME * 0.38) * 0.004;

	float ink_noise = fbm2(p * 3.4 + vec2(TIME * 0.06, -TIME * 0.05));

	// Organic sumi-ink blot ripples from footsteps, landings & monolith push
	for (int i = 0; i < 8; i++) {
		vec4 rp = ripples[i];
		float strength = rp.w;
		if (strength <= 0.001) {
			continue;
		}
		float age = rp.z;
		if (age < 0.0 || age > 3.2) {
			continue;
		}
		vec2 dvec = p - rp.xy;
		float raw_dist = length(dvec);
		if (raw_dist < 0.001 || raw_dist > 5.8) {
			continue;
		}
		// Organic jagged sumi-ink edge distortion!
		float ang = atan(dvec.y, dvec.x);
		float blot_warp = (fbm2(vec2(cos(ang), sin(ang)) * 2.3 + rp.xy * 0.5) - 0.5) * 0.32;
		float dist = max(raw_dist + blot_warp * (0.35 + raw_dist * 0.25), 0.001);

		float wave_speed = 1.95;
		float wave_front = age * wave_speed;
		float delta_r = dist - wave_front;
		float ring_env = exp(-delta_r * delta_r * 4.2);
		float decay = exp(-age * 1.15) * exp(-dist * 0.38);
		float phase = delta_r * 13.0;
		float slope = cos(phase) * ring_env * decay * strength * 0.22;
		vec2 dir = dvec / raw_dist;
		dh_dx += dir.x * slope;
		dh_dz += dir.y * slope;

		// Soft organic ink-blot stain spreading & fading into the black mirror
		float blot_ring = exp(-delta_r * delta_r * 6.5) * (0.55 + 0.75 * ink_noise);
		float inner_stain = exp(-raw_dist * raw_dist * 3.2) * exp(-age * 0.95) * (0.6 + 0.6 * ink_noise);
		ink_mark += (blot_ring * decay + inner_stain * 0.55) * strength;
	}

	vec3 n_world = normalize(vec3(-dh_dx, 1.0, -dh_dz));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// Obsidian black sumi-ink mirror PBR surface (ink stains subtly shift gloss/roughness!)
	float ink_m = clamp(ink_mark, 0.0, 1.0);
	ALBEDO = mix(vec3(0.003, 0.0035, 0.005), vec3(0.001, 0.001, 0.0015), ink_m);
	METALLIC = mix(0.78, 0.92, ink_m);
	ROUGHNESS = mix(0.042, 0.095, ink_m * 0.65);
	SPECULAR = 0.95;

	// Real-time planar mirror reflections distorted by the ink ripples!
	vec3 view_dir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	vec3 refl_dir = reflect(view_dir, n_world);
	float ndotv = clamp(dot(n_world, -view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.2);

	vec3 mirror_emit = vec3(0.015, 0.019, 0.026) * fresnel;

	// 1. Mirrored reflection of the Guiding Light Orb in the ink mirror
	if (orb_intensity > 0.001) {
		vec3 to_orb = orb_pos - v_world_pos;
		float proj = max(dot(to_orb, refl_dir), 0.0);
		vec3 closest = refl_dir * proj;
		float perp_d = length(to_orb - closest);
		float dist_att = 1.0 / (1.0 + length(to_orb) * 0.11);
		float core_refl = exp(-perp_d * perp_d * 12.0) * 1.65;
		float halo_refl = exp(-perp_d * perp_d * 1.4) * 0.30;
		float wave_shimmer = (abs(dh_dx) + abs(dh_dz)) * exp(-perp_d * 0.9) * 1.3;
		vec3 gold_col = vec3(1.0, 0.90, 0.62);
		mirror_emit += gold_col * (core_refl + halo_refl + wave_shimmer) * dist_att * orb_intensity * (0.40 + 0.60 * fresnel);
	}

	// 2. Mirrored reflection of oncoming car's headlights on the wet ink
	if (car_intensity > 0.001) {
		vec3 to_car = car_pos - v_world_pos;
		float cproj = max(dot(to_car, refl_dir), 0.0);
		float cperp = length(to_car - refl_dir * cproj);
		float catt = 1.0 / (1.0 + length(to_car) * 0.055);
		float crefl = exp(-cperp * cperp * 0.55) * 1.15;
		mirror_emit += vec3(1.0, 0.96, 0.86) * crefl * catt * car_intensity * (0.45 + 0.55 * fresnel);
	}

	// Delicate wet pale-silver meniscus glint along organic ink-ripple edges
	float crest = clamp(length(vec2(dh_dx, dh_dz)) * 4.2, 0.0, 1.0);
	mirror_emit += vec3(0.22, 0.25, 0.30) * (crest * 0.55 + ink_m * 0.16) * (0.35 + 0.65 * fresnel);

	EMISSION = mirror_emit;
}
