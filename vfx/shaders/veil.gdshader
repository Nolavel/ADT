shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;

// Falling light in a doorway (Veil). Hardly there until somebody goes through it.

uniform vec4 tint : source_color = vec4(0.75, 0.93, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

void fragment() {
	float thread = floor(UV.x * 90.0);
	float falls = fract(UV.y * (1.2 + hash(thread) * 0.8) - TIME * (0.25 + 0.35 * hash(thread + 7.0)) + hash(thread + 3.0));
	float line = smoothstep(0.5, 0.0, abs(fract(UV.x * 90.0) - 0.5)) * pow(1.0 - falls, 3.0);
	float sides = smoothstep(0.0, 0.015, UV.x) * smoothstep(1.0, 0.985, UV.x);
	float edge = 1.0 - smoothstep(0.0, 0.02, min(min(UV.x, 1.0 - UV.x), UV.y));
	ALBEDO = tint.rgb * (line * (0.35 + 1.6 * flash) + edge * 0.55 + 0.05 + flash * 0.5) * sides;
}
