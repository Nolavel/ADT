shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// One breath in the cold (world/warmth/breath_system.gd). It hangs where it was let out, drifts ahead and up, grows and
// is gone. INSTANCE_CUSTOM: when it began, seconds of `now`; how long it lasts; how big it gets; a number of its own.

uniform float now = 0.0;
uniform vec3 tint : source_color = vec3(0.80, 0.80, 0.78);
uniform float thickness = 0.34;

varying float age;
varying float own;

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
	age = (now - INSTANCE_CUSTOM.x) / max(INSTANCE_CUSTOM.y, 0.01);
	own = INSTANCE_CUSTOM.w;
	float out_ = 1.0 - exp(-3.0 * age);
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + mat3(MODEL_MATRIX) * vec3(0.0, 0.0, -0.34) * out_ + vec3(0.0, 0.16 * age, 0.0);
	float size = age < 0.0 || age > 1.0 ? 0.0 : INSTANCE_CUSTOM.z * mix(0.25, 1.0, out_);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0) + vec4(VERTEX.xy * size, 0.0, 0.0));
}

void fragment() {
	vec2 p = UV - 0.5;
	float body = wash(UV * 3.0 + own * 17.0 - vec2(0.0, age * 0.8)) * 0.65 + wash(UV * 6.5 + own * 31.0) * 0.35;
	float shape = smoothstep(0.5, 0.05, length(p)) * smoothstep(0.18, 0.75, body);
	ALBEDO = tint;
	ALPHA = thickness * shape * smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.25, 1.0, age));
}
