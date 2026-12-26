shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec4 beam_color : source_color = vec4(0.84, 0.92, 1.0, 1.0);
instance uniform float intensity = 0.22;

varying float v_y;

void vertex() {
	v_y = UV.y;
}

void fragment() {
	// UV.y = 0 at top tip (lamp), 1 at wide bottom mouth.
	float edge_fade = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.45);
	float length_fade = pow(clamp(1.0 - v_y, 0.0, 1.0), 1.35);
	float alpha = edge_fade * length_fade * intensity;
	ALBEDO = beam_color.rgb * alpha;
	ALPHA = alpha;
}
