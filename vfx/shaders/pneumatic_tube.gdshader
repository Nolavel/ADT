shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

// Translucent late-70s/80s industrial polymer pneumatic tube shader
// (docs/3D_ART_BIBLE.md). Muted cyan-amber acrylic body with Fresnel rim
// readability and moving airflow pressure rings along UV.y.

uniform vec4 tube_tint : source_color = vec4(0.32, 0.56, 0.62, 1.0);
uniform vec4 pressure_color : source_color = vec4(0.86, 0.66, 0.34, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.38;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.74;
uniform float flow_speed = 1.8;
uniform float ring_frequency = 0.14;
/** Whoever rides in it looks out: near the eye the glass is clear, metres. */
uniform vec2 clear_near = vec2(2.0, 18.0);

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);

	// Subtle moving airflow pressure bands along the tube length (UV.y in metres).
	float band_wave = sin(UV.y * ring_frequency - TIME * flow_speed * 6.28318);
	float band_mask = smoothstep(0.68, 0.96, band_wave);

	// Faint longitudinal seam ribs for industrial graphic readability.
	float seam = smoothstep(0.92, 1.0, abs(sin(UV.x * 3.14159 * 4.0)));

	vec3 col = mix(tube_tint.rgb, pressure_color.rgb, band_mask * 0.45);
	col = mix(col, col * 0.62, seam * 0.45);

	ALBEDO = col;
	ROUGHNESS = 0.22;
	SPECULAR = 0.55;
	EMISSION = pressure_color.rgb * band_mask * 0.22 + tube_tint.rgb * fresnel * 0.14;
	float away = smoothstep(clear_near.x, clear_near.y, length(VERTEX));
	ALPHA = clamp(mix(base_alpha, rim_alpha, fresnel) + band_mask * 0.16, 0.0, 0.88) * mix(0.16, 1.0, away);
}
