// A hover a few pixels long (HoverShapes.get_far_mesh). Shared by those that fly by the
// clock (artery_traffic.gdshader) and those that somebody puts in their place
// (hover_from_afar.gdshader).
//
//   COLOR            r how much of it is livery, g head lamp, b tail lamp, a what glows
//                    under it
//   UV, UV2          middle of a lamp: x, y and z, so that it can grow
// VERTEX, NORMAL and COLOR.r are those of a truck. The same corner elsewhere:
//   CUSTOM0, CUSTOM1 on a car: where it is and how much of it is livery, which way it faces
//   CUSTOM2, CUSTOM3 on a van

/// HoverShapes.Kind.
const int CAR = 0;
const int VAN = 1;
const int TRUCK = 2;

global uniform float city_lights;

/// Pixels a lamp measures at the least.
uniform float least = 1.25;

const vec3 LAMP = vec3(1.7, 0.17, 0.08);

/// How much farther out a corner of a lamp goes. `pixel` is how many metres one measures
/// there.
vec3 grow_lamp(vec3 corner, vec4 what, vec2 uv, vec2 uv2, float pixel) {
	if (max(what.g, what.b) < 0.5) {
		return vec3(0.0);
	}
	return (corner - vec3(uv, uv2.x)) * max(vec3(pixel * least) / LAMP - 1.0, vec3(0.0));
}

vec3 get_paint(vec4 what, vec3 livery) {
	return mix(vec3(0.035, 0.045, 0.055), livery, what.r);
}

vec3 get_light(vec4 what) {
	float night = 0.35 + 0.65 * city_lights;
	return vec3(1.0, 0.93, 0.80) * what.g * 5.0 * night
			+ vec3(1.0, 0.09, 0.05) * what.b * 4.5 * night
			+ vec3(0.35, 0.80, 0.78) * what.a * 1.6 * night;
}
