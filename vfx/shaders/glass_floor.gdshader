shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// The strip of glass down the middle of a horseshoe (world/ways/hull_builder.gd). UV: metres across and along.
// One sees the city through it, less of it the lower one looks. Beams carry it, and its edges are lit by night.

global uniform float city_lights;

uniform float half_wide = 1.7;
uniform float pane = 3.0;
uniform vec3 tint : source_color = vec3(0.30, 0.42, 0.50);

void fragment() {
	vec2 pixel = max(fwidth(UV), vec2(1e-4));
	float beam = abs(fract(UV.y / pane + 0.5) - 0.5) * pane;
	float edge = half_wide - abs(UV.x);
	float bar = 1.0 - smoothstep(0.10, 0.12 + pixel.y, beam);
	bar = max(bar, 1.0 - smoothstep(0.12, 0.14 + pixel.x, edge));
	bar = max(bar, 1.0 - smoothstep(0.03, 0.05 + pixel.x, abs(UV.x)));
	float slant = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(tint * 0.35, vec3(0.74, 0.77, 0.80), bar);
	ROUGHNESS = mix(0.06, 0.6, bar);
	SPECULAR = 0.6;
	EMISSION = vec3(0.86, 0.93, 1.0) * city_lights * 1.4 * (1.0 - smoothstep(0.0, 0.30, edge));
	ALPHA = mix(mix(0.24, 0.92, slant), 1.0, bar);
}
