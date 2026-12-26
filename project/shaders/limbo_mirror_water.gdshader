shader_type spatial;
render_mode specular_schlick_ggx;

// Dark Limbo Mirror-Water Shader:
// - Pure glossy black liquid mirror reflecting lights & orb cleanly
// - Up to 8 active concentric ripples perturbing surface NORMAL (zero fake plastic rings!)

uniform vec4 ripples[8]; // .xy = world (x, z), .z = age (seconds), .w = strength (0..1.5)
uniform vec3 orb_pos = vec3(0.0, 1.5, -5.0);
uniform float orb_intensity = 0.0;
uniform vec3 car_pos = vec3(62.0, 2.7, -109.0);
uniform float car_intensity = 0.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	float dh_dx = 0.0;
	float dh_dz = 0.0;

	// Ultra-subtle ambient liquid breath so the mirror feels alive
	dh_dx += cos(p.x * 1.15 + TIME * 0.55) * 0.0045;
	dh_dz += sin(p.y * 1.05 - TIME * 0.48) * 0.0045;

	// Physical concentric normal-perturbed ripples from footsteps, landings & box push
	for (int i = 0; i < 8; i++) {
		vec4 rp = ripples[i];
		float strength = rp.w;
		if (strength <= 0.001) {
			continue;
		}
		float age = rp.z;
		if (age < 0.0 || age > 2.6) {
			continue;
		}
		vec2 dvec = p - rp.xy;
		float dist = length(dvec);
		if (dist < 0.001 || dist > 6.5) {
			continue;
		}
		float wave_speed = 2.45;
		float wave_front = age * wave_speed;
		float delta_r = dist - wave_front;
		// Focused traveling ring packet + gentle trailing ripples
		float ring_env = exp(-delta_r * delta_r * 3.8);
		float trail_env = (dist < wave_front) ? exp(-abs(delta_r) * 1.35) * 0.45 : 0.0;
		float decay = exp(-age * 1.35) * exp(-dist * 0.35);
		float freq = 15.5;
		float phase = delta_r * freq;
		float slope = cos(phase) * (ring_env + trail_env) * decay * strength * 0.24;
		vec2 dir = dvec / dist;
		dh_dx += dir.x * slope;
		dh_dz += dir.y * slope;
	}

	vec3 n_world = normalize(vec3(-dh_dx, 1.0, -dh_dz));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// Obsidian black mirror-water PBR surface
	ALBEDO = vec3(0.005, 0.007, 0.012);
	METALLIC = 0.88;
	ROUGHNESS = 0.032;
	SPECULAR = 1.0;

	// Real-time planar mirror reflections distorted by the wave NORMAL!
	vec3 view_dir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	vec3 refl_dir = reflect(view_dir, n_world);
	float ndotv = clamp(dot(n_world, -view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);

	vec3 mirror_emit = vec3(0.012, 0.015, 0.022) * fresnel;

	// 1. Mirrored reflection of the Guiding Light Orb in the dark water
	if (orb_intensity > 0.001) {
		vec3 to_orb = orb_pos - v_world_pos;
		float proj = max(dot(to_orb, refl_dir), 0.0);
		vec3 closest = refl_dir * proj;
		float perp_d = length(to_orb - closest);
		float dist_att = 1.0 / (1.0 + length(to_orb) * 0.09);
		float core_refl = exp(-perp_d * perp_d * 10.5) * 2.2;
		float halo_refl = exp(-perp_d * perp_d * 1.15) * 0.42;
		float wave_shimmer = (abs(dh_dx) + abs(dh_dz)) * exp(-perp_d * 0.8) * 1.8;
		vec3 gold_col = vec3(1.0, 0.91, 0.64);
		mirror_emit += gold_col * (core_refl + halo_refl + wave_shimmer) * dist_att * orb_intensity * (0.45 + 0.55 * fresnel);
	}

	// 2. Mirrored reflection of the oncoming sedan's twin headlights
	if (car_intensity > 0.001) {
		vec3 to_car = car_pos - v_world_pos;
		float cproj = max(dot(to_car, refl_dir), 0.0);
		float cperp = length(to_car - refl_dir * cproj);
		float catt = 1.0 / (1.0 + length(to_car) * 0.045);
		float crefl = exp(-cperp * cperp * 0.45) * 1.45;
		mirror_emit += vec3(1.0, 0.96, 0.84) * crefl * catt * car_intensity * (0.5 + 0.5 * fresnel);
	}

	// Subtle glint along ripple wave crests catching dark ambient light
	float ripple_energy = clamp(length(vec2(dh_dx, dh_dz)) * 3.8, 0.0, 1.0);
	mirror_emit += vec3(0.18, 0.20, 0.24) * ripple_energy * fresnel * 0.55;

	EMISSION = mirror_emit;
}
