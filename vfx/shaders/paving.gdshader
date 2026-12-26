shader_type spatial;

// The slabs of a street on the ground (world/ways/paving.gd).
//   UV across the street from its middle and along it, metres. UV2.x half its width
// Big stones in the middle, a gutter on either side, kerbstones at the edge. Joints fade
// out before they shimmer.

uniform vec3 slab : source_color = vec3(0.33, 0.335, 0.33);
uniform vec3 kerb : source_color = vec3(0.41, 0.41, 0.395);
uniform vec3 gutter : source_color = vec3(0.115, 0.13, 0.14);

float patch_id(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(patch_id(i), patch_id(i + vec2(1.0, 0.0)), f.x),
			mix(patch_id(i + vec2(0.0, 1.0)), patch_id(i + 1.0), f.x), f.y);
}

void fragment() {
	vec2 p = UV;
	float pixel = max(max(fwidth(p.x), fwidth(p.y)), 1e-4);
	float detail = 1.0 - smoothstep(0.02, 0.25, pixel);
	float edge = UV2.x - abs(p.x);
	bool is_kerb = edge < 0.42;
	vec2 size = is_kerb ? vec2(0.42, 1.3) : vec2(1.15, 0.86);
	vec2 cell = vec2(is_kerb ? edge : p.x + UV2.x, p.y) / size;
	if (!is_kerb) {
		cell.x += 0.5 * mod(floor(cell.y), 2.0);
	}
	vec2 joint = (0.5 - abs(fract(cell) - 0.5)) * size;
	float shade = patch_id(floor(cell) + (is_kerb ? 41.0 : 0.0));
	vec3 color = (is_kerb ? kerb : slab) * (0.66 + 0.24 * shade + 0.22 * wash(p * vec2(0.33, 0.12) + 7.0));
	color *= 1.0 - 0.5 * detail * (1.0 - smoothstep(0.012, 0.035, min(joint.x, joint.y)));
	float ditch = smoothstep(0.42, 0.47, edge) * smoothstep(0.76, 0.70, edge);
	color = mix(color, gutter * (0.8 + 0.4 * shade), ditch);
	// Moss and dirt creep in from the edge.
	color = mix(color, vec3(0.12, 0.155, 0.10), 0.7 * smoothstep(0.62, 0.86, wash(p * 0.42 + 19.0) + 0.24 * smoothstep(1.1, 0.0, edge)));
	float wet = 0.75 * smoothstep(0.70, 0.80, wash(p * vec2(0.6, 0.35) + 51.0));
	ALBEDO = color;
	ROUGHNESS = mix(0.82, 0.22, max(wet, ditch * 0.6));
	SPECULAR = 0.4;
}
