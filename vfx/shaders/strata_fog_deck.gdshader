shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Painterly inter-stratum cloud / inversion deck shader (docs/3D_ART_BIBLE.md).
// Used for the two horizontal decks separating Doggerland / Manifold (Y=1000)
// and Manifold / Glare (Y=2500). Softly fades around piercing skyscrapers via
// DEPTH_TEXTURE and fades out as the camera flies straight through the plane so
// depth fog takes over seamlessly.

uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;

uniform float deck_world_y = 1000.0;
uniform vec4 base_color : source_color = vec4(0.26, 0.34, 0.39, 1.0);
uniform vec4 highlight_color : source_color = vec4(0.46, 0.56, 0.62, 1.0);
uniform float opacity = 0.62;
/// What is left of it between the clouds: there one sees through.
uniform float thinnest = 0.80;
uniform float cloud_scale = 0.00055;
uniform vec2 drift_speed = vec2(0.004, 0.0025);
uniform float soft_depth_fade = 65.0;
uniform float camera_fade_height = 95.0;
uniform float outer_fade_start = 4300.0;
uniform float outer_fade_end = 5600.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float cloud_fbm(vec2 p) {
	float v = 0.0;
	v += value_noise(p) * 0.55;
	v += value_noise(p * 2.13 + vec2(4.7, 9.2)) * 0.30;
	v += value_noise(p * 4.31 + vec2(13.1, 2.8)) * 0.15;
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_a = v_world_pos.xz * cloud_scale + drift_speed * TIME;
	vec2 uv_b = v_world_pos.xz * cloud_scale * 1.6 - drift_speed * TIME * 0.65;
	float raw_cloud = cloud_fbm(uv_a) * 0.65 + cloud_fbm(uv_b) * 0.35;

	// Softly step into broad graphic cloud shelves with clear windows below.
	float shelf = smoothstep(0.36, 0.78, raw_cloud);
	float painted_band = mix(shelf, floor(shelf * 3.0 + 0.35) / 3.0, 0.35);
	vec3 col = mix(base_color.rgb, highlight_color.rgb, painted_band);

	// Soft contact fade where towers pierce the deck.
	float raw_depth = texture(depth_tex, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_scene.xyz /= view_scene.w;
	float scene_depth = -view_scene.z;
	float frag_depth = -VERTEX.z;
	float contact_fade = clamp((scene_depth - frag_depth) / max(soft_depth_fade, 1.0), 0.0, 1.0);

	// Fade the flat plane when camera enters the deck band so env fog takes over.
	float cam_dist_y = abs(CAMERA_POSITION_WORLD.y - deck_world_y);
	float cam_fade = smoothstep(18.0, camera_fade_height, cam_dist_y);

	// Fade smoothly toward the outer 10 km world edge.
	float radial = length(v_world_pos.xz);
	float edge_fade = 1.0 - smoothstep(outer_fade_start, outer_fade_end, radial);

	// Straight down one sees through it, towards the horizon it closes.
	float slant = abs(normalize(v_world_pos - CAMERA_POSITION_WORLD).y);
	float closed = (1.0 - smoothstep(0.22, 0.44, slant)) * step(thinnest, 0.5);
	float alpha = mix(opacity * mix(thinnest, 1.0, shelf), 0.92, closed) * contact_fade * cam_fade * edge_fade;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.92);
}
