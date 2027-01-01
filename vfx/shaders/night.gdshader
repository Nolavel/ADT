shader_type canvas_item;

// =============================================================================
// night.gdshader — his eyelids, from inside (Night).
//
// `shut`: how far they are closed, from above and below. `lines`: what goes through the dark as if
// somebody else's camera looked at him. `beam`: 0 to 1, where the red under the door has got to.
// =============================================================================

uniform float shut : hint_range(0.0, 1.0) = 0.0;
uniform float lines : hint_range(0.0, 1.0) = 0.0;
uniform float beam : hint_range(0.0, 1.0) = 0.0;
uniform vec3 cold : source_color = vec3(0.55, 0.78, 0.80);
uniform vec3 red : source_color = vec3(1.0, 0.10, 0.06);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// Two lids that meet a little below the middle, soft at the edge.
	float curve = 0.10 * (1.0 - pow(abs(UV.x - 0.5) * 2.0, 2.0));
	float gap = (1.0 - shut) * 0.72;
	float from_slit = abs(UV.y - 0.54) - curve * (1.0 - shut) * 2.0;
	float dark = max(smoothstep(gap - 0.10, gap + 0.06, from_slit), smoothstep(0.55, 1.0, shut));
	vec3 color = vec3(0.0);

	if (lines > 0.0) {
		float tick = floor(TIME * 14.0);
		// A few bands that jump, each with its own snow.
		float band = 0.0;
		for (int i = 0; i < 6; i++) {
			float at = hash(vec2(tick, float(i) * 7.3));
			float high = 0.0025 + 0.014 * hash(vec2(float(i), tick * 0.37));
			float on = step(0.45, hash(vec2(tick * 0.5, float(i) + 11.0)));
			band += on * (1.0 - smoothstep(high * 0.6, high, abs(UV.y - at)));
		}
		float snow = hash(vec2(floor(UV.x * 210.0), floor(UV.y * 160.0) + tick * 3.1));
		float scan = 0.5 + 0.5 * sin(UV.y * 900.0);
		float roll = exp(-pow((fract(UV.y - TIME * 0.31) - 0.5) * 9.0, 2.0));
		color += cold * lines * (band * (0.18 + 0.42 * snow) + scan * 0.018 + roll * 0.05 * (0.4 + snow));
	}
	if (beam > 0.0 && beam < 1.0) {
		// Low down, as seen from a pillow: a thin line of light and somebody's lamp going along it.
		float line_at = exp(-pow((UV.y - 0.845) * 260.0, 2.0));
		float glow = exp(-pow((UV.y - 0.845) * 15.0, 2.0)) * step(0.845, UV.y) + line_at * 2.0;
		float along = exp(-pow((UV.x - mix(-0.15, 1.15, beam)) * 5.0, 2.0));
		float door = smoothstep(0.24, 0.27, UV.x) * (1.0 - smoothstep(0.73, 0.76, UV.x));
		color += red * door * (line_at * 0.25 + glow * along);
	}
	COLOR = vec4(color, dark);
}
