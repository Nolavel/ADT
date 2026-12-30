shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

// =============================================================================
// iris_scan_beam.gdshader — Delicate translucent tapered optical scan ray
// from an IrisAccess scanner lens (v_axial = 0.0) to EyeAnchor (v_axial = 1.0).
//
// 3-phase 1.0 s optical profile (driven via per-slot `progress` 0..1):
//   0.00 - 0.14 : rapid lock-on extension from lens to eyes in pale cyan
//   0.14 - 0.72 : gossamer translucent cone + hairline core + biometric wave
//   0.72 - 1.00 : verdict color snap (emerald PASS / vermilion BAD) & collapse
// =============================================================================

uniform vec4 scan_color : source_color = vec4(0.549, 0.898, 0.875, 1.0);
uniform vec4 verdict_color : source_color = vec4(0.498, 0.878, 0.541, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade_mul : hint_range(0.0, 1.0) = 1.0;

varying float v_axial;

void vertex() {
	// CylinderMesh spans y = -0.5 (scanner lens) to y = +0.5 (EyeAnchor)
	v_axial = clamp(VERTEX.y + 0.5, 0.0, 1.0);
}

void fragment() {
	// Phase 1: shoot out from lens (0.0) to eyes (1.0) over first 0.14 s
	float shoot_tip = smoothstep(0.0, 0.14, progress);
	float behind_tip = 1.0 - smoothstep(shoot_tip - 0.04, shoot_tip + 0.02, v_axial);
	float tip_flash = exp(-pow((v_axial - shoot_tip) * 20.0, 2.0)) * (1.0 - smoothstep(0.10, 0.22, progress));

	// Phase 3: verdict color transition & clean collapse
	float verdict_mix = smoothstep(0.70, 0.79, progress);
	float verdict_pulse = exp(-pow((progress - 0.78) * 14.0, 2.0)) * 0.35;
	float envelope = smoothstep(0.0, 0.03, progress) * (1.0 - smoothstep(0.80, 1.0, progress));

	// Gossamer translucent volumetric halo + delicate inner optical filament
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float soft_cone = pow(ndv, 2.0) * 0.18;
	float core_filament = pow(ndv, 8.5) * 0.38;

	// Fine biometric scan waves travelling lens -> eyes during read window
	float read_active = smoothstep(0.10, 0.18, progress) * (1.0 - smoothstep(0.70, 0.80, progress));
	float sweep_wave = 0.5 + 0.5 * sin(v_axial * 28.0 - progress * 44.0);
	float fine_ripple = pow(sweep_wave, 5.0) * 0.26 * read_active;

	// Gentle axial fade: crispest out of lens, airy and translucent right before the eyes
	float axial_falloff = mix(0.95, 0.62, v_axial) * smoothstep(0.0, 0.035, v_axial) * (1.0 - smoothstep(0.94, 1.0, v_axial) * 0.30);

	vec3 col = mix(scan_color.rgb, verdict_color.rgb, verdict_mix);
	// Keep saturated optical hue rather than blowing out to solid white
	vec3 final_col = mix(col, vec3(0.94, 0.99, 1.0), core_filament * 0.22);

	float intensity = (soft_cone + core_filament + fine_ripple + tip_flash * 0.65) * axial_falloff;
	intensity *= (1.0 + verdict_pulse) * behind_tip * envelope * fade_mul;

	ALBEDO = final_col * intensity * 0.72;
	ALPHA = clamp(intensity * 0.78, 0.0, 0.50);
}
