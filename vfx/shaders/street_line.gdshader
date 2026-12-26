shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// The line of light along a main street (world/ways/guiding_line.gd). A pulse runs along it, like
// blood through an artery.
//   UV.x -1 and 1 at its edges, UV.y metres along the street. NORMAL points out of it, so
// that far off it grows instead of breaking up into dots, and dims as much.

global uniform float city_lights;

uniform vec3 tint : source_color = vec3(1.0, 0.54, 0.29);
uniform float half_width = 0.07;
uniform float least = 1.5;
/// Metres from one pulse to the next, and how fast they go.
uniform float apart = 64.0;
uniform float speed = 9.0;

varying float share;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float pixel = distance(at, CAMERA_POSITION_WORLD) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float grown = max(pixel * least * 0.5 - half_width, 0.0);
	VERTEX += NORMAL * grown;
	share = half_width / (half_width + grown);
}

void fragment() {
	float behind = fract((TIME * speed - UV.y) / apart) * apart;
	float pulse = exp(-behind * 0.22) * smoothstep(0.0, 0.5, behind);
	float dusk = smoothstep(0.0, 0.25, city_lights);
	float much = mix(0.55, 0.9, dusk) + pulse * mix(2.6, 3.4, dusk);
	ALBEDO = tint * much * mix(0.18, 1.0, share);
}
