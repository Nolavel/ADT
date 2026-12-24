shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D heightmap : hint_default_black, filter_linear, repeat_disable;
uniform float height_range = 500.0;
uniform float sea_level = 0.0;
// Corners of the heightmap when it holds metres, one for every vertex
// (GroundGrading), and the metres between two of them.
uniform vec2 grid = vec2(0.0);
uniform float cell = 6.84;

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

varying float v_height;
varying vec3 v_world_pos;

float height_at(vec2 uv) {
	// Выборка нормализованной высоты [0.0, 1.0] из красного канала
	return texture(heightmap, uv).r * height_range;
}

void vertex() {
	vec2 uv = grid.x > 0.0 ? (UV * (grid - 1.0) + 0.5) / grid : UV;
	v_height = height_at(uv);
	if (grid.x > 0.0) {
		vec2 step_uv = 1.0 / grid;
		NORMAL = normalize(vec3(
				height_at(uv - vec2(step_uv.x, 0.0)) - height_at(uv + vec2(step_uv.x, 0.0)),
				2.0 * cell,
				height_at(uv - vec2(0.0, step_uv.y)) - height_at(uv + vec2(0.0, step_uv.y))));
	}
	
	// Смещение вершины по вертикали Y
	VERTEX.y = v_height;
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

void fragment() {
	if (is_in_tunnel(v_world_pos)) {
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

	// Dark coastal basalt near sea level.
	if (v_height <= sea_level + 12.0) {
		float coast_mask = smoothstep(sea_level + 12.0, sea_level, v_height);
		col = mix(col, coast_rock_color.rgb * (0.85 + 0.3 * detail_n), coast_mask);
	}

	// Subtle frost collar where the island shoreline meets the frozen sea shelf.
	if (v_height <= sea_level + 11.0) {
		float frost_mask = smoothstep(sea_level + 11.0, sea_level, v_height);
		col = mix(col, shore_frost_color.rgb, frost_mask * 0.72);
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.86, 0.74, cliff_mask * 0.4 + detail_n * 0.2);
	SPECULAR = 0.12;
}