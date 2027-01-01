shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D depth_buffer : hint_depth_texture, repeat_disable, filter_nearest;
varying vec4 grain;
varying vec4 shade;
varying float eye_depth;

void vertex() {
	grain = INSTANCE_CUSTOM;
	shade = COLOR;
	eye_depth = -MODELVIEW_MATRIX[3].z;
	float c = cos(grain.y);
	float s = sin(grain.y);
	vec2 offset = VERTEX.xy * vec2(1.0, grain.w > 0.0 ? 0.62 : 0.43);
	offset = mat2(vec2(c, s), vec2(-s, c)) * (offset * grain.x);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX[3] + vec4(offset, 0.0, 0.0));
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float weight = 1.0 - smoothstep(0.28, 0.98, dot(q, q));
	if (grain.w > 0.0) {
		vec2 uv = q * 2.6 + grain.w + vec2(0.0, grain.z);
		float n = noise2d(uv) * 0.64 + noise2d(uv * 2.63) * 0.36;
		weight *= smoothstep(0.06, 0.85, n) * exp2(-3.5 * dot(q, q));
		weight *= 1.0 - smoothstep(0.44, 0.99, q.y);
		// Soft particles: no bright disc where a puff cuts through a deck.
		float d = textureLod(depth_buffer, SCREEN_UV, 0.0).r;
		vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, d), 1.0);
		weight *= smoothstep(0.0, max(0.12, grain.x * 0.34), -p.z / max(p.w, 0.000001) - eye_depth);
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(shade.rgb) : shade.rgb;
	ALPHA = weight * shade.a;
}
