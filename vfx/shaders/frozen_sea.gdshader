shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Stylized painterly frozen sea shader for the 10 x 10 km Blackrock ice shelf.
// Follows docs/3D_ART_BIBLE.md: broad designed ice plates, graphic fracture
// seams, restrained industrial palette, no photorealistic micro-noise.

uniform float island_shore_radius = 1520.0;
uniform float outer_breakup_radius = 4550.0;
uniform float floe_scale = 0.012;

uniform vec4 ice_base_color : source_color = vec4(0.46, 0.56, 0.62, 1.0);
uniform vec4 ice_shadow_color : source_color = vec4(0.24, 0.32, 0.38, 1.0);
uniform vec4 crack_color : source_color = vec4(0.08, 0.12, 0.16, 1.0);
uniform vec4 brine_color : source_color = vec4(0.18, 0.21, 0.22, 1.0);
uniform vec4 open_water_color : source_color = vec4(0.05, 0.09, 0.13, 1.0);

varying vec3 v_world_pos;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453123);
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// Returns vec3(min_dist, second_dist - min_dist, cell_id_hash)
vec3 voronoi_plates(vec2 uv) {
	vec2 ip = floor(uv);
	vec2 fp = fract(uv);

	float d1 = 8.0;
	float d2 = 8.0;
	float id_val = 0.0;

	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 neighbor = vec2(float(x), float(y));
			vec2 cell = ip + neighbor;
			vec2 pt = neighbor + hash22(cell) * 0.85;
			float d = length(pt - fp);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id_val = hash21(cell);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}

	return vec3(d1, d2 - d1, id_val);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float radial_dist = length(xz);

	// Primary broad ice plates and secondary ridge fractures in world XZ space.
	vec3 primary = voronoi_plates(xz * floe_scale);
	vec3 secondary = voronoi_plates(xz * floe_scale * 2.4 + vec2(11.3, 4.7));

	// Quantize plate tonal value into 3 broad graphic steps for painterly planes.
	float plate_step = floor(primary.z * 3.0) / 2.0;
	vec3 col = mix(ice_shadow_color.rgb, ice_base_color.rgb, 0.35 + plate_step * 0.65);

	// Broad pressure ridges where secondary plates abut.
	float ridge_mask = 1.0 - smoothstep(0.025, 0.09, secondary.y);
	col = mix(col, ice_shadow_color.rgb * 1.08, ridge_mask * 0.55);

	// Dark structural fracture seams between primary floes.
	float crack_mask = 1.0 - smoothstep(0.012, 0.045, primary.y);
	float fine_crack_mask = 1.0 - smoothstep(0.008, 0.028, secondary.y);
	float total_crack = clamp(crack_mask + fine_crack_mask * 0.45, 0.0, 1.0);
	col = mix(col, crack_color.rgb, total_crack * 0.85);

	// Dirty industrial brine / oil collar near the island shoreline.
	float shore_band = 1.0 - smoothstep(0.0, 260.0, abs(radial_dist - island_shore_radius));
	float shore_patch = step(0.42, primary.z) * 0.4 + 0.6;
	col = mix(col, brine_color.rgb, shore_band * shore_patch * 0.52);

	// Outer shelf breakup into dark open water beyond outer_breakup_radius.
	float breakup_t = smoothstep(outer_breakup_radius - 300.0, outer_breakup_radius + 750.0, radial_dist);
	float floe_survive = step(breakup_t, primary.z * 0.85 + 0.15);
	float water_mask = clamp(breakup_t * (1.0 - floe_survive * 0.65), 0.0, 1.0);
	col = mix(col, open_water_color.rgb, water_mask);

	// Matte on purpose. Seen at a grazing angle across kilometres, anything
	// glossier turns the sun into a blown-out white patch the size of a district.
	float rough = mix(0.72, 0.85, ridge_mask);
	rough = mix(rough, 0.45, max(total_crack * 0.75, water_mask));

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.28;
}
