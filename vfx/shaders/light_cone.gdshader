shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// The light of a lamp high up on its way through dusty air (world/streets/street_view.gd): brightest at
// the lamp, gone at its foot, and soft at its sides. The mesh is a cylinder along Y, the lamp at its top.

global uniform float city_lights;

uniform vec3 tint : source_color = vec3(0.81, 0.93, 0.96);
uniform float strength = 0.085;
/// Sunlight that mirrors bring: there by day, and by night only a little of it, from floodlights.
uniform bool is_sunny = false;
uniform vec3 sun_tint : source_color = vec3(1.0, 0.80, 0.52);
uniform float long = 50.0;

varying float up;
varying vec3 world;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float drift(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	up = VERTEX.y / long + 0.5;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	float dust = 0.7 + 0.6 * drift(vec2(world.y * 0.22 + TIME * 0.05, (world.x + world.z) * 0.16 - TIME * 0.03));
	float dusk = smoothstep(0.0, 0.25, city_lights);
	ALBEDO = (is_sunny ? mix(sun_tint, tint * 0.35, dusk) : tint * dusk) * strength * across * pow(up, 1.4) * dust * smoothstep(1.0, 9.0, length(VERTEX));
}
