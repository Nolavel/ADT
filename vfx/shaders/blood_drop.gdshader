shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

// A drop on the ground and the few small ones around it (BloodDrops).

varying flat float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec2 at = UV - 0.5;
	float angle = atan(at.y, at.x);
	float edge = 0.20 + 0.05 * sin(angle * 5.0 + seed * 40.0) + 0.035 * sin(angle * 11.0 + seed * 90.0);
	float drop = smoothstep(edge, edge - 0.03, length(at));
	for (int i = 0; i < 4; i++) {
		float turn = (float(i) + seed) * 1.9;
		vec2 off = vec2(cos(turn), sin(turn)) * (0.33 + 0.1 * fract(seed * 7.0 + float(i) * 0.37));
		drop = max(drop, smoothstep(0.05, 0.03, length(at - off)));
	}
	ALBEDO = vec3(0.20, 0.008, 0.008);
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	ALPHA = drop * 0.92;
}
