shader_type canvas_item;

// =============================================================================
// hud_ink_blot.gdshader — organic torn India-ink backing for the shoulder HUD.
//
// Same domain-warped FBM + radial falloff language as key_hints_blot.gdshader
// (docs/visual_language.md), re-centred into a compact horizontal ink cloud
// so vitals and magazine sit inside warm soot ink without rectangular boxes,
// borders, tails, or neon accents.
// =============================================================================

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float stagger : hint_range(0.0, 0.7) = 0.45;
uniform float entrance_seed = 0.0;
uniform vec4 blob_color : source_color = vec4(0.02, 0.015, 0.01, 0.93);
uniform vec4 hurt_tint : source_color = vec4(0.14, 0.02, 0.015, 0.95);
uniform float hurt_mix : hint_range(0.0, 1.0) = 0.0;
uniform float impact_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float radius_scale : hint_range(0.0, 2.0) = 1.0;
uniform float edge_ragged : hint_range(0.0, 0.25) = 0.055;
uniform float warp_scale : hint_range(1.0, 12.0) = 5.2;
uniform vec2 rect_size = vec2(340.0, 180.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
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
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

float gradient_profile(float t) {
	if (t >= 1.0) {
		return 0.0;
	}
	if (t < 0.38) {
		return mix(0.98, 0.84, t / 0.38);
	}
	if (t < 0.68) {
		return mix(0.84, 0.44, (t - 0.38) / 0.30);
	}
	return mix(0.44, 0.0, (t - 0.68) / 0.32);
}

float blob(vec2 p, vec2 center, float radius, float aspect, float blob_progress) {
	if (radius_scale <= 0.0 || blob_progress <= 0.0) {
		return 0.0;
	}
	vec2 diff = (p - center) * vec2(aspect, 1.0);
	float t = length(diff) / (radius * radius_scale);
	return gradient_profile(t) * blob_progress;
}

float entrance(float blob_index, float p) {
	float start = hash(vec2(blob_index, entrance_seed)) * stagger;
	return smoothstep(start, start + 0.25, p);
}

void fragment() {
	float aspect = max(rect_size.x, 1.0) / max(rect_size.y, 1.0);
	vec2 warp = vec2(
		fbm(UV * warp_scale + vec2(entrance_seed * 1.7, 0.0)),
		fbm(UV * warp_scale + vec2(17.3 + entrance_seed, 5.1))
	) - 0.5;

	// Dry-brush bristle splash on sharp impact (damage/shot): high-frequency horizontal kick.
	float bristle = fbm(UV * vec2(warp_scale * 2.8, warp_scale * 1.6) + vec2(impact_pulse * 4.3, 9.1)) - 0.5;
	float ragged = edge_ragged + impact_pulse * 0.052;
	vec2 p = UV + warp * ragged + vec2(bristle * impact_pulse * 0.045, bristle * impact_pulse * 0.018);

	// Horizontal ink mass centred around (0.50, 0.50) — leaves soft ragged
	// splatter margins inside UV 0.05..0.95 so the blot never hits a hard edge.
	float field = 0.0;
	field += blob(p, vec2(0.50, 0.50), 0.44, aspect, entrance(0.0, progress));
	field += blob(p, vec2(0.32, 0.46), 0.38, aspect, entrance(1.0, progress));
	field += blob(p, vec2(0.68, 0.52), 0.37, aspect, entrance(2.0, progress));
	field += blob(p, vec2(0.22, 0.54), 0.29, aspect, entrance(3.0, progress));
	field += blob(p, vec2(0.78, 0.47), 0.28, aspect, entrance(4.0, progress));
	field += blob(p, vec2(0.42, 0.35), 0.26, aspect, entrance(5.0, progress));
	field += blob(p, vec2(0.60, 0.65), 0.27, aspect, entrance(6.0, progress));

	field = clamp(field, 0.0, 1.0);
	field = pow(field, 0.78);

	// Subtle comic print-paper micro-grain inside the ink mass.
	vec2 grid = mod(UV * rect_size, vec2(5.0));
	float dot_mask = step(grid.x, 1.0) * step(grid.y, 1.0);
	float rim = smoothstep(0.12, 0.42, field) * (1.0 - smoothstep(0.48, 0.86, field));
	float effective_hurt = clamp(hurt_mix * 0.65 + impact_pulse * (0.45 + rim * 0.55), 0.0, 1.0);
	vec4 ink = mix(blob_color, hurt_tint, effective_hurt);
	vec3 final_rgb = ink.rgb + vec3(0.05, 0.045, 0.035) * dot_mask * 0.25;
	COLOR = vec4(final_rgb, ink.a * field);
}
