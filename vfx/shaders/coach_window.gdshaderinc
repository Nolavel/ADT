// A window of a cabin with people in it, seen from so far that one does not see them: dark
// glass by day, lit by night. Shared by the outline of a bus (coachwork.gdshader) and the
// glass of the bus itself (coach_glass.gdshader), so that one turns into the other.

/// 0 by day, 1 when most people are at home. EnvironmentLightingSystem sets it.
global uniform float city_lights;

const vec3 WINDOW_GLASS = vec3(0.022, 0.034, 0.042);
const vec3 WINDOW_WARM = vec3(1.0, 0.69, 0.39);

/// Nobody lights a cab one drives from.
vec3 get_window_light(bool is_lit) {
	return WINDOW_WARM * mix(0.03, 0.55, is_lit ? city_lights : 0.0);
}
