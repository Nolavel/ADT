shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Steam over a pot or a drain (vfx/steam.gd): one upright sheet that turns towards the eye.
// It rises, sways, thins out towards the top and the edges, and is gone from afar. Whoever walks through it
// sees less of it the nearer it is: right before the eye a sheet is a grey pane.

uniform vec3 tint : source_color = vec3(0.74, 0.72, 0.68);
uniform float thickness = 0.42;
uniform float speed = 0.42;
// Metres: from there on it fades, and there it is gone.
uniform vec2 seen = vec2(26.0, 44.0);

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
	vec3 across = vec3(ahead.z, 0.0, -ahead.x);
	mat4 turned = mat4(vec4(across, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(ahead, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * turned;
}

void fragment() {
	float up = 1.0 - UV.y;
	float time = TIME * speed + shift;
	float sway = (wash(vec2(up * 1.3 - time * 0.6, shift)) - 0.5) * 0.5 * up;
	vec2 p = vec2((UV.x + sway) * 2.6, up * 1.9 - time);
	p += (vec2(wash(p * 1.7 + 3.0), wash(p * 1.7 + 19.0)) - 0.5) * 0.7;
	float body = wash(p) * 0.46 + wash(p * 2.3 + 7.0) * 0.32 + wash(p * 5.1 + 23.0) * 0.22;
	float side = 1.0 - abs(UV.x + sway - 0.5) * mix(2.9, 2.05, up);
	float shape = smoothstep(0.0, 0.5, side) * smoothstep(0.0, 0.12, up) * (1.0 - smoothstep(0.35, 1.0, up));
	ALPHA = thickness * shape * smoothstep(0.24, 0.92, body) * (1.0 - smoothstep(seen.x, seen.y, away))
			* smoothstep(0.7, 2.6, length(VERTEX));
	ALBEDO = tint;
}
