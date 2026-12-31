shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

// =============================================================================
// diegetic_votive_fan.gdshader — Soft additive optical projection fan linking
// the player's physical right-temple Votive capsule to the unfurled 3D ledger.
// =============================================================================

uniform vec4 beam_color : source_color = vec4(0.38, 0.80, 0.92, 1.0);
uniform float intensity : hint_range(0.01, 0.60) = 0.22;
uniform float deploy : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	if (deploy < 0.02) {
		discard;
	}
	float reach = smoothstep(0.0, 0.50, deploy);
	if (UV.y > reach) {
		discard;
	}
	float along = pow(1.0 - UV.y, 1.35) * smoothstep(0.0, 0.07, UV.y);
	float across = pow(sin(clamp(UV.x, 0.0, 1.0) * 3.14159), 1.45);
	float a = intensity * along * across * smoothstep(0.0, 0.28, deploy);
	if (a < 0.002) {
		discard;
	}
	ALBEDO = beam_color.rgb * a * 1.45;
	ALPHA = clamp(a, 0.0, 0.55);
}
