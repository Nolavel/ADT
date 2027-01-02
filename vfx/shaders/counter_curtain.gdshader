shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;

// Light that comes down over a counter (CounterCurtain). Bars of it hang close together; the lowest one
// is the brightest, for that is what tells how long one still has.

uniform vec2 size = vec2(3.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 0.34, 0.2, 1.0);
uniform float part : hint_range(0.0, 1.0) = 0.0;
uniform float strain : hint_range(0.0, 1.0) = 0.0;
const float EVERY = 0.085;

void fragment() {
	float down = UV.y * size.y;
	float edge = part * size.y;
	float flicker = 1.0 - strain * 0.45 * step(0.5, fract(sin(floor(TIME * 17.0) * 12.9898) * 43758.5));
	float inside = step(down, edge);
	float bar = 1.0 - smoothstep(0.10, 0.34, abs(fract(down / EVERY) - 0.5));
	float last = exp(-pow((down - edge) / 0.016, 2.0));
	float halo = exp(-abs(down - edge) * 9.0) * 0.16;
	float sides = smoothstep(0.0, 0.01, UV.x) * smoothstep(1.0, 0.99, UV.x);
	ALBEDO = tint.rgb * (inside * (bar * 0.75 + 0.07) * flicker + (last * 3.2 + halo) * step(0.004, part)) * sides;
}
