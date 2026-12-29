shader_type canvas_item;

// =============================================================================
// main_menu_noir.gdshader — pure comic-noir shader backdrop for Main Menu.
//
// Warm India-ink charcoal, slow drifting strata mist (Doggerland sodium glow
// below, smoky slate mid-layer, deep soot above), organic torn ink washes,
// subtle halftone/film-print grain, and soft editorial vignette. Zero flat
// rectangles, zero cyan, zero 3D startup overhead.
// =============================================================================

uniform float time_scale : hint_range(0.0, 2.0) = 0.22;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.042;
uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform vec2 parallax_offset = vec2(0.0, 0.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.04 + vec2(3.7, 1.9);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	float t = TIME * time_scale;
	vec2 uv = UV;
	float aspect = max(rect_size.x, 1.0) / max(rect_size.y, 1.0);
	vec2 p = vec2(uv.x * aspect, uv.y) + parallax_offset;

	// 1. Warm charcoal-to-soot vertical base (Glare dark ink -> Doggerland warm haze)
	vec3 top_soot = vec3(0.024, 0.022, 0.020);
	vec3 mid_slate = vec3(0.058, 0.055, 0.050);
	vec3 low_haze = vec3(0.095, 0.074, 0.048);
	vec3 col = mix(top_soot, mid_slate, smoothstep(0.05, 0.62, uv.y));
	col = mix(col, low_haze, smoothstep(0.55, 1.02, uv.y));

	// 2. Domain-warped strata mist drifting slowly across the frame
	vec2 warp = vec2(
		fbm(p * 1.45 + vec2(t * 0.25, -t * 0.08)),
		fbm(p * 1.45 + vec2(5.2 - t * 0.16, 2.7 + t * 0.10))
	) - 0.5;

	float mist_low = fbm(p * vec2(1.8, 3.2) + warp * 0.55 + vec2(t * 0.32, 0.0));
	float mist_band = smoothstep(0.28, 0.90, uv.y) * (1.0 - smoothstep(0.88, 1.08, uv.y));
	vec3 sodium_mist = vec3(0.32, 0.23, 0.12);
	col += sodium_mist * mist_low * mist_band * 0.48;

	// Upper subtle cool-ash strata haze
	float mist_high = fbm(p * vec2(1.3, 2.4) - warp * 0.45 + vec2(-t * 0.18, 4.1));
	float high_band = smoothstep(0.08, 0.48, uv.y) * (1.0 - smoothstep(0.42, 0.78, uv.y));
	vec3 ash_mist = vec3(0.17, 0.16, 0.145);
	col += ash_mist * smoothstep(0.32, 0.76, mist_high) * high_band * 0.36;

	// 3. Soft diagonal editorial light wash sweeping past the title & hammer
	float diag = dot(uv - vec2(0.38, 0.52), normalize(vec2(0.75, 0.66)));
	float shaft = exp(-diag * diag * 10.0) * smoothstep(0.95, 0.15, uv.y);
	float shaft_break = fbm(p * 2.1 + warp * 0.4 + vec2(t * 0.12, 0.0));
	col += vec3(0.26, 0.20, 0.13) * shaft * (0.45 + 0.55 * shaft_break) * 0.44;

	// 4. Organic torn India-ink washes framing top-left and right drum edge
	float ink_noise = fbm(p * 2.8 + warp * 0.75);
	float right_wash = smoothstep(0.62, 1.02, uv.x + (ink_noise - 0.5) * 0.22);
	float top_wash = smoothstep(0.28, -0.04, uv.y + (ink_noise - 0.5) * 0.18);
	float corner_ink = clamp(max(right_wash * 0.55, top_wash * 0.68), 0.0, 0.82);
	col = mix(col, vec3(0.015, 0.012, 0.010), corner_ink);

	// 5. Soft radial vignette keeping title and revolver focal center clear
	vec2 vig_d = (uv - vec2(0.48, 0.50)) * vec2(1.15, 1.25);
	float vig = smoothstep(0.42, 1.05, length(vig_d));
	col = mix(col, vec3(0.012, 0.010, 0.008), vig * 0.62);

	// 6. Subtle comic print halftone dots + animated film grain
	vec2 grid = mod(uv * rect_size, vec2(4.0));
	float halftone = step(grid.x, 1.0) * step(grid.y, 1.0);
	col += vec3(0.03, 0.026, 0.020) * halftone * 0.22;

	float grain_t = floor(TIME * 12.0);
	float grain = hash(floor(uv * rect_size) + vec2(grain_t * 17.3, grain_t * 31.7)) - 0.5;
	col += vec3(grain) * grain_strength;

	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
