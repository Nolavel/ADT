shader_type canvas_item;

// =============================================================================
// death_ink_wash.gdshader — Heavy torn India-ink wash creeping inward from the
// viewport edges on player death (Step 4C, docs/visual_language.md §10).
//
// At progress = 0.0: completely clear.
// At progress = 1.0: dense torn India-ink soot frames all four edges and washes
// softly across the fallen street, with a subtle dried-brick hem along the
// ragged inner ink boundary.
// =============================================================================

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float wash_seed : hint_range(0.0, 100.0) = 19.0;
uniform vec4 ink_color : source_color = vec4(0.014, 0.010, 0.008, 0.96);
uniform vec4 brick_rim_color : source_color = vec4(0.28, 0.048, 0.032, 0.92);
uniform float center_dim : hint_range(0.0, 0.85) = 0.42;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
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
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	// Aspect-corrected radial distance from center (0 = center, ~1 = corners)
	vec2 p = (uv - vec2(0.5)) * vec2(1.38, 1.0);
	float dist = length(p);

	// Domain-warped ink fibers pulling inward from edges
	vec2 seed_off = vec2(wash_seed * 1.37, wash_seed * 2.13);
	vec2 warp = vec2(
		fbm(uv * 3.8 + seed_off),
		fbm(uv * 3.8 + seed_off + vec2(5.2, 1.7))
	) - 0.5;
	float edge_noise = fbm(uv * 6.2 + warp * 1.35 + seed_off * 0.4);
	float bristle = fbm(uv * 17.5 + warp * 0.9);

	// Inward reach grows smoothly from outer corners (1.15) to framing the center (0.34)
	float reach = mix(1.22, 0.36, smoothstep(0.0, 1.0, progress));
	float warped_dist = dist + (edge_noise - 0.48) * 0.34 + (bristle - 0.5) * 0.11;

	float edge_mask = smoothstep(reach - 0.10, reach + 0.08, warped_dist);
	// Soft soot wash across the open center so the single word & Toss stay legible
	float inner_wash = center_dim * smoothstep(0.15, 1.0, progress);
	float alpha = clamp(max(edge_mask * ink_color.a, inner_wash), 0.0, 0.97) * smoothstep(0.0, 0.06, progress);

	// Subtle dried-blood / brick-red rim right along the inner torn edge
	float rim_band = smoothstep(reach - 0.14, reach - 0.02, warped_dist) * (1.0 - smoothstep(reach + 0.01, reach + 0.14, warped_dist));
	float rim_mix = rim_band * 0.55 * smoothstep(0.2, 0.9, progress);
	vec3 col = mix(ink_color.rgb, brick_rim_color.rgb, rim_mix);

	// Subtle dry-brush grain in the ink wash
	float paper_grain = (hash21(floor(UV * vec2(640.0, 360.0))) - 0.5) * 0.025;
	col = max(col + vec3(paper_grain), vec3(0.0));

	COLOR = vec4(col, alpha);
}
