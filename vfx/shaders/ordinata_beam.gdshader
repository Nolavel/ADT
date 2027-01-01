shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_add, shadows_disabled, fog_disabled;

uniform sampler2D depth_buffer : hint_depth_texture, repeat_disable, filter_nearest;
uniform float reach = 14.0;
uniform float haze = 1.0;
uniform bool high = false;
varying vec3 eye;
varying vec3 back;

// Narrow the proxy towards the slit. Work in lamp coordinates with +Z down the beam.
const vec2 aperture = vec2(0.116, 0.074);
const vec2 flare = vec2(0.56, 0.245);

void vertex() {
	float z = (0.5 - VERTEX.z) * reach;
	VERTEX = vec3(VERTEX.xy * 2.0 * (aperture + flare * z), -z);
	back = vec3(VERTEX.xy, z);
	eye = transpose(mat3(MODELVIEW_MATRIX)) * (-MODELVIEW_MATRIX[3].xyz);
	eye.z = -eye.z;
}

// Length of the segment inside this half-space, measured back from the exit.
float span(float slack, float slope) {
	return slope > 0.00001 ? max(slack, 0.0) / slope : 1e5;
}

void fragment() {
	vec3 ray = back - eye;
	float end = length(ray);
	ray /= max(end, 0.0001);
	vec2 edge = aperture + flare * back.z;
	float path = span(back.z, ray.z);
	path = min(path, span(reach - back.z, -ray.z));
	path = min(path, span(edge.x - back.x, flare.x * ray.z - ray.x));
	path = min(path, span(edge.x + back.x, flare.x * ray.z + ray.x));
	path = min(path, span(edge.y - back.y, flare.y * ray.z - ray.y));
	path = min(path, span(edge.y + back.y, flare.y * ray.z + ray.y));
	float start = max(0.0, end - path);
	// Stop on the first opaque pixel, including the body and the deck below us.
	float raw = textureLod(depth_buffer, SCREEN_UV, 0.0).r;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, raw), 1.0);
	end = min(end, length(p.xyz) / max(p.w, 0.000001));
	if (start >= end) {
		discard;
	}
	// Order the samples from the lens out. Cluster them near the small, bright aperture.
	vec3 a = eye + ray * (ray.z < 0.0 ? end : start);
	vec3 step_ray = ray * (ray.z < 0.0 ? -1.0 : 1.0);
	float sum = 0.0;
	for (int i = 0; i < 12; i++) {
		float u = (float(i) + 0.5) / 12.0;
		vec3 q = a + step_ray * (u * u * (end - start));
		vec2 r = q.xy / (aperture + flare * q.z);
		float rr = dot(r, r);
		float fill = exp2(-6.5 * rr) * (1.0 - smoothstep(0.68, 1.0, rr));
		float hot = exp2(-(high ? 22.0 : 36.0) * rr);
		float range = 1.0 + 1.45 * q.z;
		float fall = (1.0 - smoothstep(0.47 * reach, reach, q.z)) / (range * sqrt(range));
		sum += (fill + (high ? 2.65 : 0.9) * hot) * fall * (2.0 * u);
	}
	// Forward scattering is strongest from the oncoming side.
	float facing = pow(max(-ray.z, 0.0), 8.0);
	vec3 v = vec3(0.73, 0.86, 1.0) * sum * ((end - start) / 12.0) * haze * (0.41 + 1.20 * facing);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(v) * 0.7 : v;
	ALPHA = 1.0;
}
