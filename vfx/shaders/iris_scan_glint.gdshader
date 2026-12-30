shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

// =============================================================================
// iris_scan_glint.gdshader — Delicate aperture bloom (mode = 0) & EyeAnchor
// fine biometric scan-line glint (mode = 1).
// =============================================================================

uniform vec4 scan_color : source_color = vec4(0.549, 0.898, 0.875, 1.0);
uniform vec4 verdict_color : source_color = vec4(0.498, 0.878, 0.541, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade_mul : hint_range(0.0, 1.0) = 1.0;
// 0.0 = scanner lens aperture glint, 1.0 = eye-anchor biometric scan line + soft wash
uniform float glint_mode : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	// Camera-facing billboard while preserving node scale
	vec3 scale_xyz = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * scale_xyz.x,
		INV_VIEW_MATRIX[1] * scale_xyz.y,
		INV_VIEW_MATRIX[2] * scale_xyz.z,
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);

	float verdict_mix = smoothstep(0.70, 0.79, progress);
	float verdict_pulse = exp(-pow((progress - 0.78) * 13.0, 2.0)) * 0.40;
	vec3 col = mix(scan_color.rgb, verdict_color.rgb, verdict_mix);

	float intensity = 0.0;
	if (glint_mode < 0.5) {
		// Delicate scanner lens aperture flare
		float env = smoothstep(0.0, 0.04, progress) * (1.0 - smoothstep(0.82, 1.0, progress));
		float halo = exp(-r * r * 7.5) * 0.34;
		float core = exp(-r * r * 42.0) * 0.62;
		float flare_h = exp(-abs(p.y) * 30.0) * exp(-abs(p.x) * 4.5) * 0.28;
		intensity = (halo + core + flare_h) * env * (1.0 + verdict_pulse);
	} else {
		// EyeAnchor: fine horizontal optical scan filament + very soft airy iris halo
		float arrive = smoothstep(0.11, 0.17, progress);
		float env = arrive * (1.0 - smoothstep(0.82, 1.0, progress));

		float sweep_y = sin(progress * 26.0) * 0.16 * (1.0 - verdict_mix);
		float scan_line = exp(-abs(p.y - sweep_y) * 36.0) * exp(-pow(p.x * 1.15, 4.0)) * 0.62;

		float left_dot = exp(-length(p - vec2(-0.42, 0.0)) * 14.0) * 0.36;
		float right_dot = exp(-length(p - vec2(0.42, 0.0)) * 14.0) * 0.36;
		float ring = exp(-pow((r - 0.66) * 24.0, 2.0)) * step(0.32, abs(p.x)) * 0.22;
		float soft_glow = exp(-r * r * 3.8) * 0.16;

		intensity = (scan_line + left_dot + right_dot + ring + soft_glow) * env * (1.0 + verdict_pulse);
	}

	intensity *= fade_mul;
	vec3 final_col = mix(col, vec3(0.95, 0.99, 1.0), clamp(intensity * 0.25, 0.0, 0.32));
	ALBEDO = final_col * intensity * 0.85;
	ALPHA = clamp(intensity * 0.85, 0.0, 0.58);
}
