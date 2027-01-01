shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// The glass of a Pearl (world/watchers/watcher.gd): a bubble one only sees by its edge, and the edge has the colour of what it thinks of him.

instance uniform vec3 tint : source_color = vec3(0.45, 0.88, 1.0);
instance uniform float power = 1.0;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	ALBEDO = mix(vec3(0.75, 0.9, 1.0), tint, 0.5);
	ROUGHNESS = 0.04;
	SPECULAR = 0.7;
	ALPHA = mix(0.05, 0.75, edge);
	EMISSION = tint * edge * (0.35 + 1.5 * power);
}
