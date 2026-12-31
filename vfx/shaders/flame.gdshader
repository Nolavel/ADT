shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// A fire in a barrel (world/warmth/brazier.gd): one upright sheet that turns towards the eye. Tongues that part from
// the body and go out on their way up. From `seen.x` to `seen.y` it fades: farther off there is the light it gives.

uniform vec2 seen = vec2(70.0, 110.0);

varying float away;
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
	away = length(to_eye);
	shift = fract(at.x * 0.37 + at.z * 0.73) * 40.0;
	vec3 ahead = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(1e-4, 0.0, 0.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(ahead.z, 0.0, -ahead.x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(ahead, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float up = 1.0 - UV.y;
	float time = TIME * 1.7 + shift;
	float sway = (wash(vec2(up * 2.0 - time, shift)) - 0.5) * 0.7 * up;
	vec2 p = vec2((UV.x + sway) * 5.0, up * 2.6 - time * 1.5);
	float body = wash(p) * 0.6 + wash(p * 2.1 + 9.0) * 0.4;
	float side = 1.0 - abs(UV.x + sway - 0.5) * mix(2.2, 4.6, up);
	float heat = clamp(side, 0.0, 1.0) * (1.25 - up) + body * 0.75 - 0.62 - up * 0.42;
	heat = smoothstep(0.0, 0.62, heat) * smoothstep(0.0, 0.06, up);
	ALBEDO = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.72, 0.28), heat) * heat * 2.6 * (1.0 - smoothstep(seen.x, seen.y, away));
}
