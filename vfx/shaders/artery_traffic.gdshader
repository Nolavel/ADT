shader_type spatial;

// The hovers on the arteries (world/ways/artery_traffic.gd), one instance for one of
// them. Nobody moves them: artery_flight.gdshaderinc.
//
//   COLOR            r how much of it is livery, g head lamp, b tail lamp, a what glows
//                    under it
//   UV, UV2          middle of a lamp: x, y and z, so that it can grow

global uniform float city_lights;

#include "res://vfx/shaders/artery_flight.gdshaderinc"

/// Pixels a lamp measures at the least.
uniform float least = 1.25;
const vec3 LAMP = vec3(1.7, 0.17, 0.08);

varying vec3 livery;

void vertex() {
	Flight f = find_flight(INSTANCE_CUSTOM);
	float kind = dice(f.departure, f.first + 7);
	bool is_high = f.at.y > 2500.0;
	vec3 size = kind < 0.62 || is_high ? vec3(1.0) : kind < 0.85 ? vec3(1.12, 1.55, 1.22) : vec3(1.35, 1.95, 1.8);
	vec3 local = VERTEX;
	if (max(COLOR.g, COLOR.b) > 0.5) {
		float pixel = distance(f.at, CAMERA_POSITION_WORLD) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		vec3 middle = vec3(UV, UV2.x);
		local = middle + (local - middle) * max(vec3(pixel * least) / LAMP, vec3(1.0));
	}
	local *= size;
	VERTEX = f.is_there ? f.at + f.right * local.x + f.up * local.y - f.ahead * local.z : vec3(0.0);
	NORMAL = normalize(f.right * NORMAL.x + f.up * NORMAL.y - f.ahead * NORMAL.z);

	float tone = dice(f.departure, f.first + 13);
	vec3 low = mix(vec3(0.21, 0.09, 0.06), vec3(0.09, 0.14, 0.16), step(0.34, tone));
	low = mix(low, vec3(0.30, 0.22, 0.10), step(0.62, tone));
	low = mix(low, vec3(0.10, 0.12, 0.15), step(0.80, tone));
	livery = is_high ? mix(vec3(0.62, 0.66, 0.70), vec3(0.05, 0.06, 0.08), step(0.6, tone)) : low;
}

void fragment() {
	ALBEDO = mix(vec3(0.035, 0.045, 0.055), livery, COLOR.r);
	ROUGHNESS = 0.55;
	float night = 0.35 + 0.65 * city_lights;
	EMISSION = vec3(1.0, 0.93, 0.80) * COLOR.g * 5.0 * night
			+ vec3(1.0, 0.09, 0.05) * COLOR.b * 4.5 * night
			+ vec3(0.35, 0.80, 0.78) * COLOR.a * 1.6 * night;
}
