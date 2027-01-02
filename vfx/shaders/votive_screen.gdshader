shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// =============================================================================
// votive_screen.gdshader — Shared GPU holographic face-display shader for all
// VotiveProjector instances (1 shared material + instance uniforms, ~0.01 ms).
//
// Features:
// - Autonomous crowd living rhythm (~54% deployed, smooth 0.38s unfurl / 0.26s
//   collapse) driven entirely by TIME + votive_seed on GPU (0 GDScript ticks).
// - Automatic periodic content channel switching across 15 calm atlas tiles
//   with a crisp horizontal optical wipe + scanline glint.
// - Frosted translucent smoky-ice glass letting the NPC's eyes & face read
//   through, warm bone/amber micro-UI ink, micro-scanlines, soft feathered
//   rounded edges, and back-face optical dimming.
// - Instant crimson override to Slot 15 (BRPD witness broadcast) when
//   alert_level > 0, obeying the canonical 3-flash countdown via alert_flash.
// - Respects Lens.CLEAR..FULL (0.7..1.7 m) camera proximity fade.
// =============================================================================

#include "res://vfx/shaders/air_notice.gdshaderinc"

uniform sampler2D content_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 calm_glass_tint : source_color = vec4(0.24, 0.56, 0.68, 1.0);
uniform vec4 alert_tint : source_color = vec4(1.0, 0.14, 0.08, 1.0);
uniform float calm_glass_alpha : hint_range(0.02, 0.5) = 0.18;
uniform float calm_ink_boost : hint_range(0.5, 3.0) = 1.45;
uniform float alert_emission_boost : hint_range(1.0, 6.0) = 3.2;

// Per-NPC / per-actor instance uniforms (ZERO material duplication!)
instance uniform float votive_seed = 0.0;
// 0.0 = autonomous crowd rhythm; 1.0 = manual_deploy controls visibility; 2.0 = the same, and it shows whom the city looks for; -1.0 = dark/off
instance uniform float votive_mode = 0.0;
instance uniform float manual_deploy = 0.0;
// 0.0 = calm content; 1.0 = BRPD witness transmission (Slot 15 crimson)
instance uniform float alert_level = 0.0;
// 1.0 = lit, 0.0 = blink-off during RED·off·RED·off·RED·SOLID countdown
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

vec4 sample_channel(float idx, vec2 uv_in, float t, float seed) {
	float ci = floor(mod(idx, 16.0));
	vec2 u = uv_in;

	// Whom the city looks for takes four of the fifteen channels while it does.
	if (air_is_on > 0.5 && ci < 14.5 && (votive_mode > 1.5 || mod(ci, 4.0) < 0.5)) {
		vec2 on_air = air_notice(u, dFdx(u), dFdy(u));
		return vec4(1.0, 0.34, 0.20, clamp(on_air.r + on_air.g * 0.35, 0.0, 1.0));
	}

	// Live GPU vertical scroll on continuous feed/chat/ledger/wire channels (0, 2, 6, 13)
	bool is_scroll = (abs(ci - 0.0) < 0.5) || (abs(ci - 2.0) < 0.5)
		|| (abs(ci - 6.0) < 0.5) || (abs(ci - 13.0) < 0.5);
	if (is_scroll && u.y > 0.14 && u.y < 0.86) {
		float body_v = (u.y - 0.14) / 0.72;
		float spd = 0.042 + hash11(seed + ci) * 0.032;
		body_v = fract(body_v + t * spd);
		u.y = 0.14 + body_v * 0.72;
	}

	// Subtle live pulse on waveform / equalizer / radio channels (1, 9, 14)
	float pulse = 1.0;
	bool is_audio = (abs(ci - 1.0) < 0.5) || (abs(ci - 9.0) < 0.5) || (abs(ci - 14.0) < 0.5);
	if (is_audio) {
		float bar = floor(u.x * 16.0);
		pulse = 0.78 + 0.32 * sin(t * 5.2 + bar * 1.1 + seed * 3.0);
	}

	float col_i = mod(ci, 4.0);
	float row_i = floor(ci * 0.25);
	// Small inner padding prevents mip bleeding across adjacent atlas cells
	vec2 padded = clamp(u, vec2(0.015), vec2(0.985));
	vec2 atlas_uv = (vec2(col_i, row_i) + padded) * 0.25;
	vec4 tex = texture(content_atlas, atlas_uv);
	tex.rgb *= pulse;
	return tex;
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - NODE_POSITION_WORLD);
	// Match Lens.keep_clear() (0.7..1.7 m) unless this is the player's own deployed UI screen
	float near_fade = (votive_mode > 0.5) ? smoothstep(0.25, 0.55, cam_dist) : smoothstep(0.7, 1.7, cam_dist);
	if (near_fade < 0.01) {
		discard;
	}

	float deploy = compute_deploy(TIME, votive_seed, votive_mode, manual_deploy, alert_level);
	if (deploy < 0.015) {
		discard;
	}

	// Flip X on backface so looking from behind the NPC reads like a real glass projection
	vec2 uv = FRONT_FACING ? UV : vec2(1.0 - UV.x, UV.y);

	// Optical CRT/hologram unfurl: expands horizontally first, then vertically from a thin scan bar
	float h_open = smoothstep(0.0, 0.35, deploy);
	float v_open = smoothstep(0.22, 0.85, deploy);
	vec2 half_uv = uv - vec2(0.5);
	float x_scaled = half_uv.x / max(h_open, 0.001) + 0.5;
	float y_scaled = half_uv.y / max(v_open, 0.06) + 0.5;
	if (x_scaled < 0.0 || x_scaled > 1.0 || y_scaled < 0.0 || y_scaled > 1.0) {
		discard;
	}
	vec2 su = vec2(x_scaled, y_scaled);

	// Soft rounded holographic glass boundary (zero harsh razor corners)
	vec2 q = abs(su - vec2(0.5)) - vec2(0.42, 0.40);
	float sdf = length(max(q, vec2(0.0))) - 0.065;
	float edge_mask = 1.0 - smoothstep(-0.015, 0.025, sdf);
	if (edge_mask < 0.01) {
		discard;
	}
	float rim_glow = smoothstep(-0.035, 0.002, sdf) * edge_mask;

	// Autonomous periodic content channel switching (every 7.5 - 12.5 s)
	float chan_period = 7.5 + hash11(votive_seed * 3.17 + 19.0) * 5.0;
	float chan_clock = (TIME + votive_seed * 13.3) / chan_period;
	float chan_step = floor(chan_clock);
	float chan_frac = fract(chan_clock);
	float flip_window = 0.24 / chan_period;
	float flip_t = smoothstep(1.0 - flip_window, 1.0, chan_frac);

	float ch_a = floor(hash11(votive_seed * 7.1 + chan_step * 1.73) * 15.0);
	float ch_b = floor(hash11(votive_seed * 7.1 + (chan_step + 1.0) * 1.73) * 15.0);
	if (abs(ch_b - ch_a) < 0.5) {
		ch_b = mod(ch_a + 3.0, 15.0);
	}

	vec4 content_calm;
	float wipe_glint = 0.0;
	if (flip_t > 0.001) {
		float wipe_x = flip_t;
		float mask_b = smoothstep(wipe_x - 0.08, wipe_x + 0.02, su.x);
		vec4 sa = sample_channel(ch_a, su, TIME, votive_seed);
		vec4 sb = sample_channel(ch_b, su, TIME, votive_seed);
		content_calm = mix(sb, sa, mask_b);
		wipe_glint = exp(-abs(su.x - wipe_x) * 28.0) * 0.85 * sin(flip_t * 3.14159);
	} else {
		content_calm = sample_channel(ch_a, su, TIME, votive_seed);
	}

	// Alert slot 15 (BRPD witness broadcast)
	vec4 content_alert = sample_channel(15.0, su, TIME, votive_seed);
	float is_alert = clamp(alert_level, 0.0, 1.0);

	// Micro horizontal scanlines + subtle optical shimmer during unfurl
	float scan = 0.90 + 0.10 * sin(su.y * 190.0 + TIME * 4.0);
	float deploy_flash = (1.0 - smoothstep(0.65, 1.0, deploy)) * 0.75;

	// Calm translucent composite: cool smoky-ice glass + warm ivory/amber/ice content
	vec3 calm_col = mix(calm_glass_tint.rgb, content_calm.rgb, clamp(content_calm.a * 1.15, 0.0, 1.0));
	calm_col += calm_glass_tint.rgb * (rim_glow * 0.55 + wipe_glint + deploy_flash);
	// Whoever holds somebody against the one the city looks for has red before his eyes, and one sees that from across the street.
	float holds = step(1.5, votive_mode) * air_is_on;
	calm_col = mix(calm_col, alert_tint.rgb * 0.55 + content_calm.rgb * content_calm.a * 0.9 + alert_tint.rgb * rim_glow, holds);
	calm_col *= scan * calm_ink_boost * (1.0 + 0.6 * holds);
	float calm_alpha = clamp(calm_glass_alpha + content_calm.a * 0.74 + rim_glow * 0.24 + wipe_glint * 0.35 + deploy_flash * 0.4, 0.0, 0.92);

	// Crimson alert composite (saturated red punch across 40m street while eyes remain visible)
	float flash_gate = clamp(alert_flash, 0.0, 1.0);
	vec3 alert_col = mix(alert_tint.rgb * 1.1, vec3(1.0, 0.76, 0.68), content_alert.a * 0.42);
	alert_col = (alert_col + alert_tint.rgb * rim_glow * 0.8) * alert_emission_boost * scan;
	float alert_alpha = clamp((0.46 + content_alert.a * 0.48 + rim_glow * 0.32) * flash_gate, 0.0, 0.94);

	vec3 final_col = mix(calm_col, alert_col, is_alert);
	float final_alpha = mix(calm_alpha, alert_alpha, is_alert);

	// Back-face optical dimming (looking through the back of someone's projection)
	if (!FRONT_FACING) {
		final_alpha *= mix(0.60, 0.88, is_alert);
		final_col *= mix(0.75, 0.92, is_alert);
	}

	// Distance calm fade (far calm screens soften cleanly; crimson alert stays 100% readable)
	float far_calm = 1.0 - smoothstep(22.0, 38.0, cam_dist);
	final_alpha *= mix(far_calm, 1.0, is_alert) * edge_mask * near_fade;

	if (final_alpha < 0.01) {
		discard;
	}
	ALBEDO = final_col;
	ALPHA = final_alpha;
}
