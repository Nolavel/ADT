shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform float thrust = 0.0;
varying vec3 local_eye;
varying vec3 entry;

void vertex() {
	entry = VERTEX;
	local_eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	// Integrate only inside the small box under the moving bell. Its faces
	// never supply the outline. The bright annulus entrains a cooler core.
	vec3 direction = normalize(entry - local_eye);
	vec3 limits = (vec3(0.29, 0.5, 0.29) - sign(direction) * entry) / max(abs(direction), vec3(0.00001));
	float stride = min(min(limits.x, limits.y), limits.z) * 0.1;
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 10; i++) {
		vec3 p = entry + direction * ((float(i) + 0.5) * stride);
		float s = clamp(0.5 - p.y, 0.0, 1.0);
		float eddy = sin(39.0 * p.x + s * 15.0 - TIME * 6.0) * cos(p.z * 41.0 + s * 23.0 - TIME * 11.0);
		float r = length(p.xz) + 0.021 * eddy * s;
		float ring = (r - 0.169 + s * 0.19) / (0.039 + 0.073 * s);
		float rim = exp(-ring * ring - 7.7 * s);
		float core = exp(-r * r * (52.0 + 66.0 * s)) * (1.0 - s) * (1.0 - s);
		glow += vec3(1.0, 0.47, 0.12) * rim * 3.2 + vec3(0.51, 0.75, 1.0) * core * (0.64 + 0.31 * eddy);
	}
	ALBEDO = glow * stride * thrust * (OUTPUT_IS_SRGB ? 1.9 : 3.9) * smoothstep(0.26, 1.0, length(VERTEX));
	ALPHA = 1.0;
}
