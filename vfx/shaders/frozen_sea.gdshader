shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// World-locked pack ice. One tileable scalar field supplies the wind scour,
// pressure distortion and surface slopes at independent physical scales.
uniform sampler2D field : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D supports : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D coast : filter_linear, repeat_disable, hint_default_black;
uniform mat4 to_grid;
uniform float outer_breakup_radius = 4550.0;
uniform float floe_scale = 0.012;

uniform vec4 ice_base_color : source_color = vec4(0.46, 0.56, 0.62, 1.0);
uniform vec4 ice_shadow_color : source_color = vec4(0.24, 0.32, 0.38, 1.0);
uniform vec4 crack_color : source_color = vec4(0.08, 0.12, 0.16, 1.0);
uniform vec4 brine_color : source_color = vec4(0.18, 0.21, 0.22, 1.0);
uniform vec4 open_water_color : source_color = vec4(0.05, 0.09, 0.13, 1.0);

varying vec3 v_world_pos;

vec3 floe_seed(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}

// Separation of the two closest centres and the nearest plate's age.
vec2 plates(vec2 uv) {
	vec2 ip = floor(uv);
	vec2 fp = fract(uv);
	float first = 8.0;
	float second = 8.0;
	float age = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 n = vec2(float(x), float(y));
			vec3 seed = floe_seed(ip + n);
			vec2 v = n + seed.xy * 0.8 - fp;
			float d = dot(v, v);
			if (d < first) {
				second = first;
				first = d;
				age = seed.z;
			} else {
				second = min(second, d);
			}
		}
	}
	return vec2(sqrt(second) - sqrt(first), age);
}

float grain(vec2 p) {
	return texture(field, p).r - 0.5;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float radial_dist = length(xz);

	// Rotate the short axis across the prevailing wind. Distances in metres.
	vec2 wind = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * xz;
	float broad = grain(xz / 730.0);
	float drift = grain(wind / vec2(257.0, 86.0));
	float mottling = grain(xz / 63.0);
	float scour = grain(wind / vec2(21.0, 7.2));
	float frost = smoothstep(-0.06, 0.29, broad + 0.54 * drift + 0.33 * mottling + 0.18 * scour);
	vec2 bend = vec2(broad, grain(wind / 460.0)) * 24.0
			+ vec2(mottling, drift) * 3.2 + vec2(scour, -scour) * 0.36;
	vec2 pack = plates((xz + bend) * floe_scale);
	float seam = pack.x / floe_scale;
	float pixel = max(fwidth(wind.x), fwidth(wind.y));
	float blur = max(0.025, fwidth(seam));
	float stress = smoothstep(-0.15, 0.18, grain(wind / 840.0) + 0.38 * mottling);
	float width = 0.055 + 0.58 * stress * stress;
	float split = (1.0 - smoothstep(width, width + blur, seam)) * width / (width + blur * 0.38);
	float lip = (1.0 - smoothstep(width, width + 1.6 + blur, seam)) * stress;
	lip *= 1.0 - smoothstep(0.6, 4.0, pixel);
	// Thin refrozen veins running beneath an opaque wind crust.
	float near_ice = 1.0 - smoothstep(12.0, 55.0, length(VERTEX));
	float grit = grain(xz / 1.65) * near_ice;
	float vein = grain(wind / vec2(180.0, 85.0) + 0.41) + 0.022 * scour;
	float aa = max(fwidth(vein), 0.001);
	float hair = (1.0 - smoothstep(0.001, 0.003 + aa, abs(vein))) * 0.004 / (0.004 + aa);
	hair *= smoothstep(-0.15, 0.14, mottling) * (1.0 - frost);
	// Short brittle fractures on the bare patches. Fade before minification.
	if (near_ice > 0.0) {
		float branch = plates((xz + bend * 0.035) * 0.38).x;
		float line = 1.0 - smoothstep(0.002, 0.005 + pixel * 0.4, branch);
		hair = max(hair, line * near_ice * smoothstep(-0.08, 0.2, scour + mottling) * (1.0 - frost));
	}
	vec3 blue = mix(ice_shadow_color.rgb * vec3(0.52, 0.86, 1.03), ice_base_color.rgb,
			clamp(0.43 + 0.76 * mottling + 0.18 * pack.y, 0.0, 1.0));
	vec3 snow = vec3(0.56, 0.67, 0.72);
	vec3 col = mix(blue, snow, 0.67 * frost);
	col *= 1.0 + 0.26 * drift + 0.18 * scour + 0.28 * grit;
	col = mix(col, snow, max(hair, lip * (0.65 + mottling)));
	col = mix(col, crack_color.rgb, split * (0.4 + 0.57 * stress));
	// From far off a crust is only a pattern. There the floes are read again: each in a tone
	// of its own, with a seam round it wide enough to be seen (docs/3D_ART_BIBLE.md).
	float far_off = smoothstep(130.0, 520.0, length(VERTEX));
	if (far_off > 0.0) {
		vec2 broken = plates((xz + bend) * floe_scale * 2.4 + vec2(11.3, 4.7));
		vec3 floe = mix(ice_shadow_color.rgb, ice_base_color.rgb, 0.35 + floor(pack.y * 3.0) * 0.325);
		floe = mix(floe, snow, 0.16 * frost);
		float seams = max(1.0 - smoothstep(0.012, 0.045, pack.x), 0.45 - 0.45 * smoothstep(0.008, 0.028, broken.x));
		col = mix(col, mix(floe, crack_color.rgb, seams * 0.85), far_off);
	}

	// A dirty tide mark, wet pressure seam and wind-loaded apron of shards.
	vec2 grid = (to_grid * vec4(v_world_pos, 1.0)).xz;
	vec2 coast_uv = grid / vec2(textureSize(coast, 0)) + 0.5;
	float land = texture(coast, coast_uv).r;
	float contact = land * (1.0 + 0.14 * mottling + 0.08 * scour);
	float wash = smoothstep(0.08, 0.83, contact);
	float rubble = smoothstep(0.46, 0.76, contact) * (1.0 - smoothstep(0.78, 0.93, contact));
	float wet = smoothstep(0.81, 0.97, contact);
	col = mix(col, brine_color.rgb, wash * 0.69);
	col = mix(col, snow, rubble * clamp(0.33 + 1.8 * mottling + scour, 0.0, 0.9));
	col = mix(col, crack_color.rgb, wet * 0.88);
	float relief = 0.15 * rubble + 0.11 * wash * scour;
	vec4 site = texture(supports, xz / (8.0 * vec2(textureSize(supports, 0))) + 0.5);
	if (site.b > 0.0 && pixel < 2.5) {
		vec2 rel = mod(xz - site.rg * 48.0 + 24.0, 48.0) - 24.0;
		float radius = site.b * 8.0;
		float dist = (site.a > 0.75 ? max(abs(rel.x), abs(rel.y)) : length(rel)) - radius;
		float fade = (1.0 - smoothstep(3.3, 5.2, dist)) * (1.0 - smoothstep(0.65, 2.5, pixel));
		float d = dist + 0.54 * scour + 0.29 * mottling;
		float foot = 1.0 - smoothstep(0.03, 0.46 + pixel, d);
		float ring = smoothstep(0.1, 0.5, d) * (1.0 - smoothstep(0.58, 1.5 + 0.65 * drift, d));
		float angle = atan(rel.y, rel.x + 0.0001);
		float fault = abs(sin(angle * 5.0 + 0.42 * sin(angle * 3.0) + 0.4 * mottling + 0.25 * scour));
		float ray = (1.0 - smoothstep(0.012, 0.09 + pixel, fault)) * (1.0 - smoothstep(0.03, 0.5, pixel));
		float chips = ring * clamp(0.61 + scour + mottling, 0.05, 1.0);
		col = mix(col, ice_shadow_color.rgb * 0.48, fade * 0.52);
		col = mix(col, snow, chips * fade);
		col = mix(col, crack_color.rgb, max(foot, ray * 0.76) * fade);
		relief += (0.18 * chips - 0.04 * ray) * fade;
		wet = max(wet, foot * fade);
	}
	float edge = smoothstep(outer_breakup_radius - 300.0, outer_breakup_radius + 750.0, radial_dist);
	float water = edge * (1.0 - 0.65 * step(edge, pack.y * 0.85 + 0.15));
	col = mix(col, open_water_color.rgb, water);

	// Derive view-space relief without displacing the floor or the ice piles.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	float height = relief + 0.09 * lip - 0.045 * split + 0.0015 * grit + 0.012 * scour + 0.05 * frost;
	vec3 slope = (dFdx(height) * r1 + dFdy(height) * r2) * sign(det) / max(abs(det), 1e-8);
	NORMAL = normalize(NORMAL - clamp(slope, vec3(-0.28), vec3(0.28)) * (1.0 - water));
	float far_view = smoothstep(65.0, 380.0, length(VERTEX));
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.32, 0.82, max(frost, lip) * (1.0 - wet)), 0.75, far_view);
	SPECULAR = mix(0.34, 0.18, frost);
}
