shader_type spatial;

// Dedicated painterly concrete/rust shader for Lower Doggerland Blender kits.
// Single material, zero textures, object-local metre coordinates so strokes
// never swim or shimmer. Matches docs/3D_ART_BIBLE.md §6–§7.
//
// Vertex color contract (COLOR_0 exported from Blender):
//   COLOR.rgb = linear muted industrial base paint
//   COLOR.a   = 1.0 for opaque paint, < 1.0 for emissive lamps/windows
//               (lower alpha = brighter emission).

const float LAMP_GAIN = 7.5;

global uniform float city_lights;
uniform bool by_night = false;

varying vec3 local_pos;
varying vec3 local_nrm;

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	local_pos = VERTEX;
	local_nrm = NORMAL;
}

void fragment() {
	bool is_flat = abs(local_nrm.y) > 0.72;
	vec2 uv_m = is_flat ? local_pos.xz : vec2(abs(local_nrm.x) > 0.7 ? local_pos.z : local_pos.x, local_pos.y);

	// Fade high-frequency brush strokes before sub-pixel aliasing.
	float detail = 1.0 - smoothstep(0.015, 0.095, length(fwidth(uv_m)));
	float broad = wash(uv_m * vec2(0.75, 0.62));
	float drag = wash(uv_m * vec2(5.5, 2.8) + broad * 1.9);
	float brush = mix(broad, drag, 0.36 * detail);

	vec3 paint = COLOR.rgb * (0.80 + 0.30 * smoothstep(0.24, 0.70, brush));

	if (!is_flat) {
		// Vertical rain soot & rust drips from parapets/lintels.
		float drip = smoothstep(0.60, 0.80, wash(uv_m * vec2(3.6, 0.32)));
		paint *= 1.0 - 0.22 * drip;
		// Ground-level volcanic dampness / splash grime near local Y = 0..1.6 m.
		float damp = 1.0 - smoothstep(0.0, 1.6, max(local_pos.y, 0.0));
		paint *= 1.0 - 0.26 * damp;
	} else if (local_nrm.y > 0.72) {
		// Subtle rooftop pooling/weathering variation.
		float puddle = smoothstep(0.62, 0.84, wash(uv_m * 0.48 + vec2(4.1, 2.7)));
		paint *= 1.0 - 0.14 * puddle;
	}

	float lamp = (1.0 - COLOR.a) * (by_night ? smoothstep(0.0, 0.25, city_lights) : 1.0);
	ALBEDO = paint;
	EMISSION = COLOR.rgb * lamp * LAMP_GAIN;
	ROUGHNESS = clamp(0.64 + 0.20 * brush - (is_flat && local_nrm.y > 0.72 ? 0.10 : 0.0), 0.38, 0.92);
	METALLIC = 0.10;
}
