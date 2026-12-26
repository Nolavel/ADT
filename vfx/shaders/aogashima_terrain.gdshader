shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D heightmap : hint_default_black, filter_linear, repeat_disable;
uniform float height_range = 500.0;
uniform float sea_level = 0.0;
// In the game the mesh has its heights itself (GroundPicture). The flat plane that the
// editor shows reads them from the image.
uniform bool has_heights = false;

// Цветовые палитры рельефа
uniform vec4 land_color : source_color = vec4(0.18, 0.38, 0.12, 1.0);
uniform vec4 cliff_color : source_color = vec4(0.28, 0.25, 0.22, 1.0);
uniform vec4 coast_rock_color : source_color = vec4(0.15, 0.14, 0.13, 1.0);
uniform vec4 shore_frost_color : source_color = vec4(0.36, 0.44, 0.49, 1.0);

// Where the metro runs through the rim: the middle of the tunnel from end to end
// and half of its width and height. HoverMetroSystem sets it. The terrain is a
// surface, and what of it hangs in there is not drawn.
uniform vec3 tunnel_from = vec3(0.0);
uniform vec3 tunnel_to = vec3(0.0);
uniform vec2 tunnel_half = vec2(0.0);
// The mouths of the tunnels people walk through (GroundOpenings): three rows of a matrix
// for each, from the world into a cube from -1 to 1.
const int MOST_OPENINGS = 8;
uniform vec4 openings[24];
uniform int opening_count = 0;

varying float v_height;
varying vec3 v_world_pos;

void vertex() {
	if (!has_heights) {
		// Нормализованная высота [0.0, 1.0] из красного канала
		VERTEX.y = texture(heightmap, UV).r * height_range;
	}
	v_height = VERTEX.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float _hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float _value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = _hash21(i);
	float b = _hash21(i + vec2(1.0, 0.0));
	float c = _hash21(i + vec2(0.0, 1.0));
	float d = _hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

bool is_in_tunnel(vec3 p) {
	vec3 way = tunnel_to - tunnel_from;
	float along = dot(p - tunnel_from, way) / max(dot(way, way), 1.0);
	vec3 off = p - tunnel_from - way * along;
	return along > 0.0 && along < 1.0 && abs(off.y) < tunnel_half.y && length(off.xz) < tunnel_half.x;
}

bool is_in_an_opening(vec3 p) {
	vec4 at = vec4(p, 1.0);
	for (int i = 0; i < min(opening_count, MOST_OPENINGS); i++) {
		vec3 inside = abs(vec3(dot(openings[i * 3], at), dot(openings[i * 3 + 1], at), dot(openings[i * 3 + 2], at)));
		if (max(inside.x, max(inside.y, inside.z)) < 1.0) {
			return true;
		}
	}
	return false;
}

void fragment() {
	if (is_in_tunnel(v_world_pos) || is_in_an_opening(v_world_pos)) {
		discard;
	}
	// Slope steepness for cliff strata on the caldera rim and coastal bluffs.
	float slope = 1.0 - (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float macro_n = _value_noise(v_world_pos.xz * 0.012);
	float detail_n = _value_noise(v_world_pos.xz * 0.065);
	float breakup = macro_n * 0.65 + detail_n * 0.35;

	// Temper saturated green into painterly cool volcanic moss/slate (docs/3D_ART_BIBLE.md).
	vec3 moss_base = mix(land_color.rgb, vec3(0.14, 0.22, 0.16), 0.55);
	vec3 moss_warm = vec3(0.20, 0.23, 0.15);
	vec3 col = mix(moss_base * 0.84, moss_warm * 1.05, breakup);

	// Stratified volcanic rock cliffs with horizontal elevation bands.
	float strata = sin(v_height * 0.28 + macro_n * 2.2) * 0.5 + 0.5;
	vec3 rock_col = mix(cliff_color.rgb * 0.72, cliff_color.rgb * 1.15, strata * 0.6 + detail_n * 0.4);
	float cliff_mask = smoothstep(0.20, 0.50, slope);
	col = mix(col, rock_col, cliff_mask);

	// The waterline is horizontal in world space even on transformed terrain.
	float height = v_world_pos.y - sea_level;
	float wet = 0.0;
	if (height < 18.0) {
		vec2 rock = v_world_pos.xz + vec2(0.4, -0.6) * height;
		float joints = _value_noise(rock * 0.56);
		float grain = _value_noise(rock * 3.9);
		float h = height + (detail_n - 0.5) * 4.0 + (joints - 0.5) * 1.3;
		float bed = 1.0 - smoothstep(3.0, 15.0, h);
		float layers = fract(h * 0.57 + grain * 0.1);
		vec3 basalt = mix(coast_rock_color.rgb, vec3(0.088, 0.11, 0.13), joints);
		basalt *= (0.64 + 0.63 * grain) * (0.55 + 0.45 * smoothstep(0.0, 0.27, layers));
		col = mix(col, basalt, bed);
		float snow = smoothstep(0.32, 0.71, joints + grain * 0.26 - slope * 0.56);
		float rime = snow * (1.0 - smoothstep(1.0, 8.0, h));
		wet = 1.0 - smoothstep(0.04, 0.6 + 1.2 * joints, height + 0.19 * grain);
		col = mix(col, shore_frost_color.rgb * 1.75, rime);
		col = mix(col, basalt * 0.25, wet);
	}
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.86, 0.74, cliff_mask * 0.4 + detail_n * 0.2), 0.38, wet);
	SPECULAR = 0.12 + wet * 0.18;
}
