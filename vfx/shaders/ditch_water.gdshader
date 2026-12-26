shader_type spatial;

// Meltwater in the ditch beside a street (world/ways/street_builder.gd), on its way downhill.
//   UV across and along, metres. UV2.x how fast it runs along the street, and which way

uniform vec3 deep : source_color = vec3(0.10, 0.17, 0.18);
uniform vec3 foam : source_color = vec3(0.62, 0.74, 0.75);
uniform float width = 0.66;

float patch_id(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(patch_id(i), patch_id(i + vec2(1.0, 0.0)), f.x),
			mix(patch_id(i + vec2(0.0, 1.0)), patch_id(i + 1.0), f.x), f.y);
}

/// Long streaks, and where they thicken there is foam.
float streaks(vec2 p) {
	return wash(p * vec2(13.0, 1.1)) * 0.6 + wash(p * vec2(23.0, 2.6) + 7.0) * 0.4;
}

void fragment() {
	// Two copies that take turns, so that a bend in the speed never stretches them.
	float cycle = TIME * 0.5;
	vec2 phase = fract(vec2(cycle, cycle + 0.5));
	float a = streaks(UV - vec2(0.0, UV2.x * phase.x * 2.6));
	float b = streaks(UV + 31.0 - vec2(0.0, UV2.x * phase.y * 2.6));
	float run = mix(a, b, abs(phase.x * 2.0 - 1.0));
	float detail = 1.0 - smoothstep(0.02, 0.2, max(fwidth(UV.x), fwidth(UV.y)));
	float edge = min(UV.x, width - UV.x);
	float white = smoothstep(0.62, 0.80, run + 0.14 * smoothstep(0.09, 0.0, edge)) * (0.25 + 0.75 * abs(UV2.x));
	ALBEDO = mix(deep, foam, 0.55 * white * detail);
	ROUGHNESS = mix(0.09, 0.5, white * detail);
	SPECULAR = 0.6;
	NORMAL = normalize(NORMAL + detail * 0.22 * vec3(run - 0.5, 0.0, 0.0));
}
