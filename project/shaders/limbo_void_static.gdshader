shader_type canvas_item;

// Full-screen Void Static / Stray-from-the-Light Distortion Shader:
// - Ramps smoothly from 0.0 (invisible) to 1.0 (overwhelming dark film grain +
//   vignette + horizontal scanline glitch + subtle chromatic split).

uniform float intensity : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	if (intensity <= 0.001) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		vec2 uv = UV;
		vec2 centered = uv - vec2(0.5);
		float dist = length(centered) * 1.45;

		// High-frequency animated film static grain
		float t_snap = floor(TIME * 28.0);
		float grain = hash12(floor(uv * vec2(420.0, 240.0)) + vec2(t_snap * 13.7, t_snap * 7.3));

		// Subtle horizontal tearing bands when intensity rises
		float band_seed = hash12(vec2(floor(uv.y * 55.0), t_snap));
		float band = step(0.92 - intensity * 0.18, band_seed) * intensity;

		// Dark oppressive vignette closing in from the edges
		float vig = smoothstep(0.18, 1.05, dist) * (0.55 + 0.45 * intensity);

		// Mix dark ink static & pale flickering snow
		float snow = smoothstep(0.45, 0.98, grain) * intensity * 0.42;
		vec3 col = vec3(0.02, 0.022, 0.03) + vec3(0.75, 0.78, 0.85) * (snow + band * 0.25);

		float alpha = clamp(vig * intensity * 1.15 + snow * 0.85 + band * 0.35 + intensity * intensity * 0.45, 0.0, 0.96);
		COLOR = vec4(col, alpha);
	}
}
