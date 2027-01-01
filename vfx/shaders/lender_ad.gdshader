shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, blend_mix, shadows_disabled;

// What the lenders throw up with his own Votive when he is late (world/trade/loan/lender_ad.gd). The words are Label3D.

#include "res://vfx/shaders/smile.gdshaderinc"

const vec3 PINK = vec3(1.0, 0.16, 0.52);
uniform float ratio = 1.78;
/// How much of what is behind it one does not see.
uniform float solid = 0.86;
/// Out of a line across, 0 to 1.
uniform float deploy : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	VERTEX.z += VERTEX.x * VERTEX.x * 0.35;
}

void fragment() {
	float wide = smoothstep(0.0, 0.45, deploy);
	float high = mix(0.03, 1.0, smoothstep(0.35, 1.0, deploy));
	vec2 uv = (UV - 0.5) / vec2(max(wide, 0.001), high) + 0.5;
	if (deploy < 0.01 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		discard;
	}
	vec2 in_by = min(uv, 1.0 - uv) * vec2(ratio, 1.0);
	float edge = 1.0 - smoothstep(0.012, 0.022, min(in_by.x, in_by.y));
	/// It talks.
	float open = 0.45 + 0.35 * abs(sin(TIME * 5.1) * sin(TIME * 3.3));
	vec2 seen = smile((uv - vec2(0.5, 0.30)) * vec2(ratio, 1.0), 0.50, open);
	float row = 0.92 + 0.08 * cos((UV.y * 70.0 + TIME * 1.5) * 6.28318);
	ALBEDO = (PINK * (0.10 + 0.16 * uv.y + edge * 1.2 + seen.y * 1.5) + mix(PINK, vec3(1.0), 0.8) * seen.x * 1.3) * row;
	ALPHA = clamp(solid + edge + seen.x, 0.0, 0.98);
}
