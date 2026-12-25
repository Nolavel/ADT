shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The light a hover on an artery leaves behind it: from afar the stream is this, not the
// hovers. White for whoever comes towards one, red for whoever flies away, as with any
// road by night. The mesh is a strip from 0 to 1 along Z, a unit wide.

global uniform float city_lights;

#include "res://vfx/shaders/artery_flight.gdshaderinc"

/// Seconds of its way that still glow.
uniform float lasts = 0.75;
/// Pixels it is wide at the least, and metres.
uniform float least = 1.7;
uniform float wide = 0.85;
uniform float energy = 1.0;
/// What is left of it by day.
uniform float by_day = 0.34;
/// Metres from the middle of a car, a van and a truck to where it begins.
const float TAILS[3] = { 2.3, 2.8, 4.45 };

varying vec3 glow;
varying vec2 on_strip;

void vertex() {
	Flight f = find_flight(INSTANCE_CUSTOM);
	vec3 to_eye = CAMERA_POSITION_WORLD - f.at;
	float away = length(to_eye);
	float pixel = away * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float broad = max(wide, pixel * least);
	float back = TAILS[f.kind] + VERTEX.z * f.speed * lasts;
	vec3 middle = f.at + f.up * 0.7 - f.ahead * back;
	vec3 across = normalize(cross(f.ahead, to_eye) + vec3(0.0, 1e-4, 0.0));
	VERTEX = f.is_there && f.speed > 12.0 ? middle + across * VERTEX.x * broad : vec3(0.0);
	float comes = smoothstep(-0.25, 0.25, dot(f.ahead, to_eye / away));
	vec3 low = mix(vec3(1.0, 0.13, 0.06), vec3(1.0, 0.86, 0.62), comes);
	vec3 high = mix(vec3(1.0, 0.22, 0.30), vec3(0.75, 0.92, 1.0), comes);
	glow = mix(low, high, smoothstep(900.0, 2400.0, f.at.y))
			* energy * mix(by_day, 1.0, city_lights) * min(wide / broad * 2.2, 1.0)
			* (1.0 - 0.75 * smoothstep(1500.0, 6000.0, away));
	on_strip = UV;
}

void fragment() {
	float edge = 1.0 - abs(on_strip.x * 2.0 - 1.0);
	float fade = (1.0 - on_strip.y);
	ALBEDO = glow * smoothstep(0.0, 0.6, edge) * fade * fade;
}
