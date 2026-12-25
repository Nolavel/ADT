// What somebody wears, near and far alike. The cloth is painted grey, 0.5 the middle
// of it, and `worn` says which garment it belongs to.

uniform sampler2D painted : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D worn : filter_linear_mipmap, repeat_disable;

vec3 dress(vec3 colour, vec3 garment, vec3 upper, vec3 lower, vec3 accent) {
	float all = garment.r + garment.g + garment.b;
	vec3 dye = (upper * garment.r + lower * garment.g + accent * garment.b) / max(all, 0.001);
	return mix(colour, dye * colour.g * 2.0, clamp(all, 0.0, 1.0));
}

// Nothing of a body is drawn nearer to the camera than an arm's length: what Lens does
// for an ordinary material (core/characters/lens.gd), the same distances.
bool is_before_the_lens(vec3 at, vec2 pixel, float all_from) {
	float grain = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
	return smoothstep(all_from * 0.41, all_from, length(at)) <= grain;
}
