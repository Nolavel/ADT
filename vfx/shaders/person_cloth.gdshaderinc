// What somebody wears, near and far alike. The cloth is painted grey, 0.5 the middle
// of it, and `worn` says which garment it belongs to.

uniform sampler2D painted : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D worn : filter_linear_mipmap, repeat_disable;

vec3 dress(vec3 colour, vec3 garment, vec3 upper, vec3 lower, vec3 accent) {
	float all = garment.r + garment.g + garment.b;
	vec3 dye = (upper * garment.r + lower * garment.g + accent * garment.b) / max(all, 0.001);
	return mix(colour, dye * colour.g * 2.0, clamp(all, 0.0, 1.0));
}

float blot(vec2 at) {
	vec2 cell = floor(at);
	vec2 in_cell = fract(at);
	vec2 to = in_cell * in_cell * (3.0 - 2.0 * in_cell);
	vec4 corner = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)), dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7)),
			dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(cell + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(corner.x, corner.y, to.x), mix(corner.z, corner.w, to.x), to.y);
}

// Where blood has got onto the cloth, 0 to 1: a few stains with ragged edges, and what has sprayed round them.
float stained(vec2 uv, float blood) {
	float big = blot(uv * 15.0 + 3.7) * 0.6 + blot(uv * 41.0) * 0.28 + blot(uv * 110.0) * 0.12;
	float line = mix(0.84, 0.62, blood);
	float spray = step(0.93 - blood * 0.05, blot(uv * 170.0)) * smoothstep(line - 0.24, line - 0.05, big);
	return max(smoothstep(line - 0.012, line + 0.02, big), spray);
}

// Nothing of a body is drawn nearer to the camera than an arm's length: what Lens does
// for an ordinary material (core/characters/lens.gd), the same distances.
bool is_before_the_lens(vec3 at, vec2 pixel, float all_from) {
	float grain = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
	return smoothstep(all_from * 0.41, all_from, length(at)) <= grain;
}
