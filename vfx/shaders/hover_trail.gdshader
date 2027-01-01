shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// What HoverTrail draws: bright in the middle, nothing at the edges, and nothing right before the eye.

uniform float energy = 1.5;
uniform vec2 near = vec2(3.0, 8.0);

varying float away;

void vertex() {
	away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float middle = 1.0 - abs(UV.x * 2.0 - 1.0);
	float glow = middle * middle * 0.45 + smoothstep(0.72, 1.0, middle);
	ALBEDO = COLOR.rgb * glow * energy * smoothstep(near.x, near.y, away);
}
