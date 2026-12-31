shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// What a sign throws on the wall behind it and into the thick air round it. INSTANCE_CUSTOM.rgb: its colour, a: how much.
// UV 0 to 1 over a sheet twice as large as the sign.

global uniform float city_lights;

varying flat vec4 color;

void vertex() {
	color = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 out_there = max(abs(UV - 0.5) * 2.0 - 0.30, 0.0) / 0.70;
	float left = 1.0 - clamp(length(out_there), 0.0, 1.0);
	ALBEDO = color.rgb * color.a * left * left * left * mix(0.18, 1.0, smoothstep(0.0, 0.25, city_lights));
}
