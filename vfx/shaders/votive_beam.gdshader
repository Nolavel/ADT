shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

// =============================================================================
// votive_beam.gdshader — Ultra-delicate translucent optical projection fan from
// the right-temple capsule lens to the curved Votive face screen.
//
// Shares the EXACT same GPU deploy envelope as votive_screen.gdshader via
// identical instance uniforms (votive_seed, votive_mode, manual_deploy,
// alert_level, alert_flash) so beam and screen unfurl in 100% lockstep with
// zero per-frame CPU updates. Smoothly vanishes past 10 m to keep distant
// crowds razor-clean.
// =============================================================================

uniform vec4 calm_beam_color : source_color = vec4(0.36, 0.76, 0.88, 1.0);
uniform vec4 alert_beam_color : source_color = vec4(1.0, 0.16, 0.09, 1.0);
uniform float calm_intensity : hint_range(0.01, 0.50) = 0.22;
uniform float alert_intensity : hint_range(0.02, 0.80) = 0.40;

instance uniform float votive_seed = 0.0;
instance uniform float votive_mode = 0.0;
instance uniform float manual_deploy = 0.0;
instance uniform float alert_level = 0.0;
instance uniform float alert_flash = 1.0;

float hash11(float p) {
	return fract(sin(p * 127.1 + 311.7) * 43758.5453123);
}

float compute_deploy(float t, float seed, float mode_val, float man_val, float alert_val) {
	float d = 0.0;
	if (mode_val > 0.5) {
		d = clamp(man_val, 0.0, 1.0);
	} else if (mode_val < -0.5) {
		d = 0.0;
	} else {
		float period = 20.0 + hash11(seed * 1.13 + 7.0) * 16.0;
		float duty = 0.50 + hash11(seed * 2.41 + 3.0) * 0.12;
		float active_dur = period * duty;
		float phase = mod(t + seed * 5.17, period);
		float in_env = smoothstep(0.0, 0.38, phase);
		float out_env = 1.0 - smoothstep(active_dur - 0.26, active_dur, phase);
		d = in_env * out_env;
	}
	return max(d, clamp(alert_val, 0.0, 1.0));
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - NODE_POSITION_WORLD);
	float near_fade = (votive_mode > 0.5) ? smoothstep(0.25, 0.55, cam_dist) : smoothstep(0.7, 1.7, cam_dist);
	float far_fade = 1.0 - smoothstep(6.5, 11.5, cam_dist);
	if (near_fade * far_fade < 0.01) {
		discard;
	}

	float deploy = compute_deploy(TIME, votive_seed, votive_mode, manual_deploy, alert_level);
	if (deploy < 0.02) {
		discard;
	}

	// UV.y = 0 at temple lens, UV.y = 1 at screen edge; beam shoots outward as deploy rises
	float reach = smoothstep(0.0, 0.45, deploy);
	if (UV.y > reach) {
		discard;
	}

	// Bright concentrated point right out of the lens, feathering softly toward the screen
	float along = pow(1.0 - UV.y, 1.35) * smoothstep(0.0, 0.08, UV.y);
	// Soft lateral falloff so cone edges never look like hard polygon triangles
	float across = sin(clamp(UV.x, 0.0, 1.0) * 3.14159);
	across = pow(across, 1.4);

	float is_alert = clamp(alert_level, 0.0, 1.0);
	float flash_gate = mix(1.0, clamp(alert_flash, 0.0, 1.0), is_alert);
	vec3 col = mix(calm_beam_color.rgb, alert_beam_color.rgb, is_alert);
	float strength = mix(calm_intensity, alert_intensity, is_alert) * along * across * flash_gate * near_fade * far_fade * smoothstep(0.0, 0.25, deploy);

	if (strength < 0.002) {
		discard;
	}
	ALBEDO = col * strength;
	ALPHA = clamp(strength, 0.0, 0.65);
}
