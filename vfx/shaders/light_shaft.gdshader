shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Light on its way from a well of the great gallery to the floor, and what it lights of the
// floor where no lamp is lent out (world/ways/gallery.gd, WellLights).
//   UV.x from the well to the floor, UV.y across. On the floor: across the walk and along it.

global uniform float city_lights;

uniform bool on_the_floor = false;
uniform vec3 day : source_color = vec3(1.0, 0.88, 0.70);
uniform vec3 lamp : source_color = vec3(1.0, 0.60, 0.30);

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
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dusk = smoothstep(0.0, 0.25, city_lights);
	float away = length(VERTEX);
	vec3 light = mix(day, lamp * 0.32, dusk);
	float much;
	if (on_the_floor) {
		float edge = smoothstep(0.0, 0.07, UV.y) * smoothstep(1.0, 0.93, UV.y) * smoothstep(1.0, 0.9, UV.x);
		much = 0.30 * edge * smoothstep(42.0, 64.0, away);
	} else {
		float edge = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.72, UV.y);
		float dust = 0.55 + 0.75 * drift(vec2(world.y * 0.55 + TIME * 0.10, (world.x + world.z) * 0.32 - TIME * 0.06));
		much = 0.030 * edge * mix(1.0, 0.45, UV.x) * dust * smoothstep(1.5, 7.0, away) * mix(1.0, 0.16, smoothstep(24.0, 130.0, away));
		// One looks through many of them far off, and there the rock is colder.
		light = mix(light, light * vec3(0.72, 0.86, 1.08), smoothstep(30.0, 140.0, away));
	}
	ALBEDO = light * much;
}
