shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// The island: what its rock is made of.
uniform sampler2D heightmap : hint_default_black, filter_linear, repeat_disable;
uniform float height_range = 500.0;
uniform float sea_level = 0.0;
// In the game the mesh has its heights itself (GroundPicture). The flat plane that the
// editor shows reads them from the image.
uniform bool has_heights = false;

// The pictures of the streets (tools/street_kit/make_grain.py): patches of tone and stains that run down, and broken planes.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D cells : filter_linear_mipmap, repeat_enable;
// Black volcanic rock in beds, ash where it is level, what is left of the moss, and snow on every ledge.
uniform vec4 rock_color : source_color = vec4(0.30, 0.32, 0.325, 1.0);
uniform vec4 ash_color : source_color = vec4(0.225, 0.225, 0.215, 1.0);
uniform vec4 moss_color : source_color = vec4(0.235, 0.27, 0.185, 1.0);
uniform vec4 snow_color : source_color = vec4(0.66, 0.70, 0.725, 1.0);
/// None at 0, at 1 only the steepest rock is bare.
uniform float snowfall : hint_range(0.0, 1.0) = 0.45;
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

void fragment() {
	if (is_in_tunnel(v_world_pos)) {
		discard;
	}
	vec3 out_there = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float slope = 1.0 - out_there.y;
	vec3 at = v_world_pos;
	// From afar the hill is a few large masses: what is small has gone by then.
	float near = 1.0 - smoothstep(120.0, 700.0, length(VERTEX));
	float broad = texture(grain, at.xz / 900.0).r;
	float patches = texture(grain, at.xz / 190.0 + 0.31).r;
	float detail_n = texture(grain, at.xz / 74.0 + 0.67).r;

	// The rock is looked at from two sides, x and z, and where it is level from above.
	float side = smoothstep(0.35, 0.65, abs(out_there.x) / (abs(out_there.x) + abs(out_there.z) + 0.001));
	float level = 1.0 - smoothstep(0.10, 0.24, slope + (patches - 0.5) * 0.10);
	vec2 big = vec2(1.0 / 170.0, 1.0 / 88.0);
	vec2 small = vec2(1.0 / 43.0, 1.0 / 25.0);
	// Beds dip a little and lie one over the other: soft ones stand back, hard ones stick out.
	float layer = at.y + at.x * 0.07 - at.z * 0.04 + (patches - 0.5) * 9.0;
	float bed = texture(grain, vec2(layer / 105.0, 0.37)).r;
	float seam = texture(grain, vec2(layer / 31.0, 0.81)).r;
	float shard = mix(texture(cells, at.xy * big).g, texture(cells, at.zy * big).g, side);
	float chip = mix(texture(cells, at.xy * small + 0.5).g, texture(cells, at.zy * small + 0.5).g, side);
	float ran = mix(texture(grain, vec2(at.x / 62.0, at.y / 110.0)).g, texture(grain, vec2(at.z / 62.0, at.y / 110.0)).g, side);

	// Every broken plane looks another way.
	vec3 aside = normalize(vec3(out_there.z, 0.0, -out_there.x) + vec3(0.001, 0.0, 0.0));
	float broken = 1.0 - level * 0.75;
	vec3 bent = normalize(out_there + aside * ((shard - 0.5) * 0.55 + (chip - 0.5) * 0.30 * near) * broken
			+ vec3(0.0, 1.0, 0.0) * ((fract(shard * 7.3) - 0.5) * 0.45 + (fract(chip * 5.1) - 0.5) * 0.22 * near + (bed - 0.5) * 0.30) * broken);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);

	vec3 rock_col = rock_color.rgb * mix(0.45, 1.60, shard * mix(0.15, 0.30, near) + chip * 0.20 + bed * mix(0.12, 0.25, near) + broad * mix(0.53, 0.25, near));
	rock_col *= mix(1.0, 0.55, smoothstep(0.55, 0.75, seam) * mix(0.15, 1.0, near));
	rock_col = mix(rock_col, vec3(0.105, 0.080, 0.060), 0.45 * smoothstep(0.55, 0.85, broad * 0.6 + bed * 0.4));
	rock_col *= mix(1.0, 0.45, smoothstep(0.62, 0.88, ran) * mix(0.25, 1.0, near));
	vec3 ash = ash_color.rgb * mix(0.65, 1.25, detail_n);
	ash = mix(ash, moss_color.rgb * mix(0.7, 1.2, detail_n), 0.75 * smoothstep(0.45, 0.75, broad * 0.5 + patches * 0.5));
	vec3 col = mix(rock_col, ash, level);

	// Snow stays where the plane is level enough, and lies in drifts, not everywhere.
	float lies = bent.y + (patches - 0.5) * 0.35 + (detail_n - 0.5) * 0.22 + (broad - 0.5) * 0.45
			+ smoothstep(130.0, 420.0, at.y) * 0.16;
	float white = smoothstep(1.14 - snowfall * 0.45, 1.26 - snowfall * 0.45, lies);
	// Meltwater froze where it ran.
	white = max(white, 0.55 * near * (1.0 - level) * smoothstep(0.88, 0.98, 1.0 - ran + (patches - 0.5) * 0.30) * smoothstep(0.45, 0.7, patches));
	col = mix(col, snow_color.rgb * mix(0.80, 1.0, chip), white);

	// The waterline is horizontal in world space even on transformed terrain.
	float height = v_world_pos.y - sea_level;
	float wet = 0.0;
	if (height < 18.0) {
		vec2 rock = v_world_pos.xz + vec2(0.4, -0.6) * height;
		float joints = _value_noise(rock * 0.56);
		float grit = _value_noise(rock * 3.9);
		float h = height + (detail_n - 0.5) * 4.0 + (joints - 0.5) * 1.3;
		float bed = 1.0 - smoothstep(3.0, 15.0, h);
		float layers = fract(h * 0.57 + grit * 0.1);
		vec3 basalt = mix(coast_rock_color.rgb, vec3(0.088, 0.11, 0.13), joints);
		basalt *= (0.64 + 0.63 * grit) * (0.55 + 0.45 * smoothstep(0.0, 0.27, layers));
		col = mix(col, basalt, bed);
		float snow = smoothstep(0.32, 0.71, joints + grit * 0.26 - slope * 0.56);
		float rime = snow * (1.0 - smoothstep(1.0, 8.0, h));
		wet = 1.0 - smoothstep(0.04, 0.6 + 1.2 * joints, height + 0.19 * grit);
		col = mix(col, shore_frost_color.rgb * 1.75, rime);
		col = mix(col, basalt * 0.25, wet);
	}
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.88, 0.62, smoothstep(0.55, 0.80, ran) * (1.0 - level)), 0.38, wet);
	SPECULAR = 0.12 + wet * 0.18;
}
