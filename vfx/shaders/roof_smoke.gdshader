shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;

// Smoke off the roof of a tower that ends below the smog (world/warmth/roof_smoke.gd): this is what the smog is made of.
// An upright sheet that turns towards the eye, leaning with the wind, the same for all of them.

uniform vec3 by_day : source_color = vec3(0.115, 0.095, 0.075);
uniform vec3 by_night : source_color = vec3(0.075, 0.050, 0.030);
uniform float thickness = 0.92;
global uniform float city_lights;

varying float shift;

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + 1.0), f.x), f.y);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	shift = fract(at.x * 0.0137 + at.z * 0.0073) * 40.0;
	vec3 ahead = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(1e-4, 0.0, 0.0));
	vec3 across = vec3(ahead.z, 0.0, -ahead.x);
	float up = 1.0 - UV.y;
	vec3 lean = vec3(0.55, 0.0, 0.30) * up * up * length(MODEL_MATRIX[1].xyz) * 0.6;
	vec3 there = at + across * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0) + lean;
	VERTEX = (VIEW_MATRIX * vec4(there, 1.0)).xyz;
}

void fragment() {
	float up = 1.0 - UV.y;
	float time = TIME * 0.055 + shift;
	vec2 p = vec2(UV.x * 2.4, up * 2.8 - time * 2.6);
	p += (vec2(wash(p * 1.4 + 3.0), wash(p * 1.4 + 19.0)) - 0.5) * 0.9;
	float body = wash(p) * 0.5 + wash(p * 2.2 + 7.0) * 0.3 + wash(p * 4.7 + 23.0) * 0.2;
	float side = 1.0 - abs(UV.x - 0.5) * mix(7.0, 2.1, smoothstep(0.0, 0.7, up));
	float shape = smoothstep(0.0, 0.55, side) * smoothstep(0.0, 0.03, up) * (1.0 - smoothstep(0.45, 1.0, up));
	ALBEDO = mix(by_day, by_night, smoothstep(0.0, 0.25, city_lights));
	ALPHA = thickness * shape * smoothstep(0.20, 0.78, body);
}
