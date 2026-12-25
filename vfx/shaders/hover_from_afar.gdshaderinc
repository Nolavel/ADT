// A hover a few pixels long (HoverShapes.get_far_mesh). Shared by those that fly by the
// clock (artery_traffic.gdshader) and those that somebody puts in their place
// (hover_from_afar.gdshader).
//
//   COLOR            r how much of it is livery, g head lamp, b tail lamp, a what glows
//                    under it
//   UV, UV2          middle of a lamp: x, y and z, so that it can grow

global uniform float city_lights;

/// Pixels a lamp measures at the least.
uniform float least = 1.25;

const vec3 LAMP = vec3(1.7, 0.17, 0.08);

/// `pixel` is how many metres one measures there.
vec3 grow_lamp(vec3 corner, vec4 what, vec2 uv, vec2 uv2, float pixel) {
	if (max(what.g, what.b) < 0.5) {
		return corner;
	}
	vec3 middle = vec3(uv, uv2.x);
	return middle + (corner - middle) * max(vec3(pixel * least) / LAMP, vec3(1.0));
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
