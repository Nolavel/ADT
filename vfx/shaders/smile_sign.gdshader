shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;

// The smile on the wall of a lender (world/trade/loan/loan_counter.gd). It opens when somebody stands before it.

#include "res://vfx/shaders/smile.gdshaderinc"

const vec3 PINK = vec3(1.0, 0.16, 0.52);
uniform float ratio = 2.2;
instance uniform float open = 0.35;

void fragment() {
	vec2 seen = smile((UV - vec2(0.5, 0.42)) * vec2(ratio, 1.0), 0.72, open);
	ALBEDO = PINK * seen.y * 2.2 + mix(PINK, vec3(1.0), 0.82) * seen.x * 1.7;
	ALPHA = clamp(seen.x + seen.y * 0.95, 0.0, 1.0);
}
