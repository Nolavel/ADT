shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// =============================================================================
// diegetic_votive_glass.gdshader — Translucent curved 3D holographic glass
// plane for the player's interactive temple Votive ledger and focused item tag
// ([I] Diegetic Inventory). Uses filter_linear (no mipmap blur) so small
// typography stays razor-crisp in 3D perspective at 720p..4K.
// =============================================================================

uniform sampler2D ui_tex : source_color, filter_linear, repeat_disable;
uniform vec4 glass_tint : source_color = vec4(0.05, 0.13, 0.18, 1.0);
uniform vec4 rim_tint : source_color = vec4(0.48, 0.86, 0.96, 1.0);
uniform float glass_alpha : hint_range(0.05, 0.92) = 0.64;
uniform float ink_boost : hint_range(0.8, 2.4) = 1.24;
uniform float deploy : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	if (deploy < 0.015) {
		discard;
	}

	// Optical horizontal-then-vertical unfurl matching votive_screen.gdshader
	float h_open = smoothstep(0.0, 0.42, deploy);
	float v_open = smoothstep(0.20, 0.92, deploy);
	vec2 half_uv = UV - vec2(0.5);
	float x_s = half_uv.x / max(h_open, 0.001) + 0.5;
	float y_s = half_uv.y / max(v_open, 0.04) + 0.5;
	if (x_s < 0.0 || x_s > 1.0 || y_s < 0.0 || y_s > 1.0) {
		discard;
	}
	vec2 uv = vec2(x_s, y_s);

	// Soft rounded holographic glass boundary with delicate luminous edge
	vec2 q = abs(uv - vec2(0.5)) - vec2(0.464, 0.448);
	float sdf = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.026;
	float body_mask = 1.0 - smoothstep(-0.009, 0.011, sdf);
	if (body_mask < 0.01) {
		discard;
	}

	float rim = smoothstep(-0.018, -0.002, sdf) * body_mask;
	float scan = 0.96 + 0.04 * sin(uv.y * 280.0 + TIME * 1.4);
	float horiz_grad = 0.92 + 0.08 * sin(uv.x * 3.14159);

	vec4 ui = texture(ui_tex, uv);
	vec3 glass_col = glass_tint.rgb * scan * horiz_grad + rim_tint.rgb * rim * 0.72;
	vec3 out_col = mix(glass_col, ui.rgb * ink_boost, clamp(ui.a, 0.0, 1.0));
	float fade_env = smoothstep(0.0, 0.30, deploy);
	float out_alpha = clamp(glass_alpha * body_mask + rim * 0.34 + ui.a * 0.96, 0.0, 0.98) * body_mask * fade_env;

	ALBEDO = out_col;
	ALPHA = out_alpha;
}
