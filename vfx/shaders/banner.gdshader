shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

// A long cloth under the ridge of the great gallery (world/ways/gallery.gd). It hangs from
// its upper end, and the draught through the mountain turns it.
//   UV across and down it, UV2.x how long it is, metres

uniform vec3 cloth : source_color = vec3(0.50, 0.17, 0.11);
uniform vec3 hem : source_color = vec3(0.62, 0.47, 0.27);

varying float shade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float own = fract(sin(dot(origin.xz + UV2.yy, vec2(12.9898, 78.233))) * 43758.5453) * 6.2831;
	float down = UV.y * UV2.x;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + own);
	float turn = (0.9 * sin(TIME * 0.7 + own - down * 0.55) + 0.6 * sin(TIME * 1.33 + own * 1.7 - down * 0.9)) * UV.y * gust;
	float wide = (UV.x - 0.5) * 0.95;
	VERTEX.x += wide * (cos(turn) - 1.0) + 0.55 * UV.y * UV.y * sin(TIME * 0.6 + own - down * 0.35) * gust;
	VERTEX.z += wide * sin(turn) + (0.7 * UV.y * UV.y + 0.18 * UV.y * sin(TIME * 1.9 + own - down * 1.4)) * gust;
	NORMAL = normalize(vec3(-sin(turn), 0.0, cos(turn)));
	shade = 0.78 + 0.22 * sin(turn * 2.0 + down * 1.3);
}

void fragment() {
	float edge = max(smoothstep(0.90, 0.93, UV.x), smoothstep(0.10, 0.07, UV.x));
	float mark = step(0.80, UV.y) * step(UV.y, 0.83);
	ALBEDO = mix(cloth, hem, max(edge, mark) * 0.7) * shade;
	ROUGHNESS = 0.95;
	BACKLIGHT = cloth * 0.55;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
