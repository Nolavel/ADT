shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// =============================================================================
// weather_precip.gdshader — Single-draw-call GPU-wrapped atmospheric particle
// volume with real-time sky-occlusion height map (WeatherSystem).
//
// Each MultiMesh instance carries a stable random seed in INSTANCE_CUSTOM:
//   r, g, b = normalized [0..1) initial position inside the repeating box
//   a       = per-flake size / speed / density threshold seed [0..1)
//
// Sky occlusion (`roof_height_map`, RFloat world-space Y of the highest solid
// roof / awning / skybridge / building / floor hit from the sky above each
// cell): precipitation particles strictly exist ONLY where `world_pos.y` is
// above `blocked_y`, so snow never materializes beneath awnings, under bridges,
// inside covered back-alleys, or through solid buildings and pavement.
// =============================================================================

uniform vec3 anchor_pos = vec3(0.0);
uniform vec3 cam_pos = vec3(0.0);
uniform vec3 box_size = vec3(24.0, 14.0, 24.0);
uniform float now = 0.0;
uniform float precip_amount : hint_range(0.0, 1.0) = 0.0;
uniform float warm_mote_amount : hint_range(0.0, 1.0) = 0.0;
uniform float streak_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 wind_velocity = vec3(2.2, -3.2, 0.8);
uniform vec3 flake_color : source_color = vec3(0.90, 0.92, 0.95);
uniform vec3 warm_mote_color : source_color = vec3(1.0, 0.90, 0.62);
uniform float near_clear = 1.4;

uniform sampler2D roof_height_map : filter_nearest, repeat_disable;
uniform vec2 occ_origin_xz = vec2(0.0);
uniform float occ_span_m = 30.8;
uniform float occ_enabled = 0.0;

varying float v_alpha;
varying float v_is_mote;
varying float v_seed;

void vertex() {
	vec3 seed_xyz = INSTANCE_CUSTOM.rgb;
	float s = INSTANCE_CUSTOM.a;
	v_seed = s;

	// Decide whether this instance is active based on precipitation vs warm Glare motes.
	bool is_mote = warm_mote_amount > precip_amount;
	v_is_mote = is_mote ? 1.0 : 0.0;
	float density = is_mote ? (warm_mote_amount * 0.28) : precip_amount;

	if (s > density || density <= 0.005) {
		v_alpha = 0.0;
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float speed_mul = mix(0.76, 1.34, fract(s * 13.73));
		vec3 vel;
		if (is_mote) {
			// Glare warm air: gentle rising thermal drift + slow lazy meander.
			vel = vec3(
				sin(now * 0.35 + s * 29.0) * 0.28 + wind_velocity.x * 0.12,
				0.42 * speed_mul,
				cos(now * 0.31 + s * 41.0) * 0.28 + wind_velocity.z * 0.12
			);
		} else {
			// Doggerland / Manifold: wind-driven snowfall with gentle organic turbulence.
			float sway_t = now * (1.35 + fract(s * 7.1) * 0.9) + s * 37.0;
			float sway_amp = mix(0.65, 0.22, streak_factor);
			vel = wind_velocity * speed_mul + vec3(sin(sway_t) * sway_amp, 0.0, cos(sway_t * 0.87) * sway_amp);
		}

		// Infinite world-space wrapped position around forward-biased anchor (true parallax, zero CPU work).
		vec3 wrapped = fract(seed_xyz + (vel * now - anchor_pos) / box_size) - 0.5;
		vec3 world_pos = anchor_pos + wrapped * box_size;

		// Physical sky-occlusion gate: snow only exists above the highest blocking roof/bridge/wall/floor.
		float sky_vis = 1.0;
		if (!is_mote && occ_enabled > 0.5) {
			vec2 occ_uv = (world_pos.xz - occ_origin_xz) / occ_span_m;
			if (occ_uv.x < 0.0 || occ_uv.x > 1.0 || occ_uv.y < 0.0 || occ_uv.y > 1.0) {
				sky_vis = 0.0;
			} else {
				float blocked_y = texture(roof_height_map, occ_uv).r;
				// Smooth 0.45 m cushion above the hit surface so flakes dissolve cleanly on roofs/pavement.
				sky_vis = smoothstep(blocked_y + 0.05, blocked_y + 0.55, world_pos.y);
			}
		}

		if (sky_vis <= 0.01) {
			v_alpha = 0.0;
			POSITION = vec4(2.0, 2.0, 2.0, 1.0);
		} else {
			// Smooth boundary fade so particles never pop at box walls or clip into the lens.
			vec3 edge_d = 0.5 - abs(wrapped);
			float box_fade = smoothstep(0.0, 0.12, min(edge_d.x, min(edge_d.y, edge_d.z)));
			float cam_dist = length(world_pos - cam_pos);
			float near_fade = smoothstep(near_clear, near_clear + 1.8, cam_dist);
			float far_fade = 1.0 - smoothstep(14.0, 21.0, cam_dist);

			// Soft density ramp on the threshold edge so newly activated flakes fade in smoothly.
			float thresh_fade = smoothstep(density, max(density - 0.10, 0.0), s);

			// Project velocity into view space so blizzard streaks tilt authentically with the wind.
			vec3 view_pos = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
			vec2 v_dir = (mat3(VIEW_MATRIX) * vel).xy;
			float v_len = length(v_dir);
			vec2 axis_y = v_len > 0.05 ? (v_dir / v_len) : vec2(0.0, -1.0);
			vec2 axis_x = vec2(-axis_y.y, axis_y.x);

			float base_size = is_mote
					? mix(0.040, 0.075, fract(s * 23.17))
					: mix(0.048, 0.094, fract(s * 19.31)) * mix(1.0, 0.78, streak_factor);
			float stretch = is_mote ? 1.0 : mix(1.12, 5.2, streak_factor);
			vec2 quad_off = axis_x * (VERTEX.x * base_size) + axis_y * (VERTEX.y * base_size * stretch);

			POSITION = PROJECTION_MATRIX * vec4(view_pos + vec3(quad_off, 0.0), 1.0);
			float peak_alpha = is_mote ? 0.44 : mix(0.70, 0.84, streak_factor);
			v_alpha = peak_alpha * sky_vis * box_fade * near_fade * far_fade * thresh_fade;
		}
	}
}

void fragment() {
	if (v_alpha <= 0.004) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 >= 1.0) {
		discard;
	}
	float soft = pow(1.0 - r2, mix(1.25, 1.05, v_is_mote));
	float shimmer = v_is_mote > 0.5 ? (0.76 + 0.24 * sin(now * 2.2 + v_seed * 51.0)) : 1.0;
	ALBEDO = mix(flake_color, warm_mote_color, v_is_mote);
	ALPHA = v_alpha * soft * shimmer;
}
