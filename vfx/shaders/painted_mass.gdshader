shader_type spatial;

// Whatever people ride in and wait at (core/world/mass_builder.gd): cars, buses,
// platforms, lifts. One surface for all of it, the colour of a mass is in its
// vertices. COLOR.a says how a mass is lit: 1 is paint, less is a lamp, and the
// less the brighter.
//
// The strokes lie in the thing's own metres, so they travel with a train.

/// Brightness of a lamp at COLOR.a = 0.
const float LAMP = 8.0;

/// 0 by day, 1 when most people are at home. EnvironmentLightingSystem sets it.
global uniform float city_lights;
/// Lamps that burn when the city lights do: those of a street.
uniform bool by_night = false;
/// What is painted in LIVERY_KEY takes this colour, or in a MultiMesh the custom
/// data of the instance (HoverShapes).
instance uniform vec3 livery : source_color = vec3(0.35, 0.33, 0.30);
const vec3 LIVERY_KEY = vec3(1.0, 0.0, 1.0);

varying vec3 at;
varying vec3 facing;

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

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	if (distance(COLOR.rgb, LIVERY_KEY) < 0.01) {
		COLOR.rgb = INSTANCE_CUSTOM.a > 0.0 ? INSTANCE_CUSTOM.rgb : livery;
	}
}

void fragment() {
	bool is_flat = abs(facing.y) > 0.7;
	vec2 p = is_flat ? at.xz : vec2(abs(facing.x) > 0.7 ? at.z : at.x, at.y);
	// Fine strokes go before they start to shimmer.
	float detail = 1.0 - smoothstep(0.012, 0.085, length(fwidth(p)));
	float broad = wash(p * vec2(0.9, 0.7));
	float drag = wash(p * vec2(7.0, 3.5) + broad * 1.8);
	float brush = mix(broad, drag, 0.35 * detail);
	vec3 paint = COLOR.rgb * (0.82 + 0.28 * smoothstep(0.25, 0.68, brush));
	if (!is_flat) {
		// Rust and soot run down.
		paint *= 1.0 - 0.18 * smoothstep(0.65, 0.80, wash(p * vec2(4.0, 0.35)));
	}
	float lamp = (1.0 - COLOR.a) * (by_night ? smoothstep(0.0, 0.25, city_lights) : 1.0);
	ALBEDO = paint;
	EMISSION = COLOR.rgb * lamp * LAMP;
	ROUGHNESS = 0.62 + 0.18 * brush;
	METALLIC = 0.12;
}
