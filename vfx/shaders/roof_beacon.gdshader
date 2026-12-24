shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

// A light on a roof, one quad of the MultiMesh in world/city_lights/roof_beacons.gd.
// The flash runs through the city as a wave from the landmark outwards. Fog does
// not dim it, distance does: it is there to be seen from the other end.

global uniform float city_lights;

uniform vec3 color : source_color = vec3(1.0, 0.24, 0.14);
uniform vec3 landmark_color : source_color = vec3(0.86, 0.95, 1.0);
uniform float energy : hint_range(0.0, 8.0) = 1.4;
/// Where the landmark stands on the map.
uniform vec2 landmark = vec2(-2.426, 37.574);
/// Seconds between two flashes of one light.
uniform float period = 6.0;
/// Metres a second.
uniform float wave_speed = 900.0;
/// Radius of the glow: never less than this many metres, nor than this share of
/// the distance.
uniform float radius = 5.0;
uniform float radius_from_afar = 0.007;

varying flat vec3 glow;

void vertex() {
	vec3 roof = MODEL_MATRIX[3].xyz;
	float away = distance(roof, CAMERA_POSITION_WORLD);
	float from_landmark = distance(roof.xz, landmark);
	float since = fract(TIME / period - from_landmark / (wave_speed * period));
	float flash = smoothstep(0.0, 0.04, since) * exp(-since * 5.0);
	bool is_landmark = from_landmark < 1.0;

	glow = (is_landmark ? landmark_color : color) * energy * (0.12 + flash)
			* exp(-away / 5000.0) * smoothstep(0.0, 0.25, city_lights);
	// By day there is nothing to draw.
	float size = city_lights > 0.001 ? max(radius, away * radius_from_afar) * (is_landmark ? 1.8 : 1.0) : 0.0;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float edge = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	ALBEDO = glow * (smoothstep(0.72, 0.9, edge) + edge * edge * edge);
}
