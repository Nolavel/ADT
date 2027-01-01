shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, blend_mix, shadows_disabled;

// The card the player's Votive throws up of himself (core/world/on_air/standing_card.gd). The words are Label3D.

uniform vec4 tint : source_color = vec4(0.45, 0.88, 0.94, 1.0);
/// Out of a line across, 0 to 1.
uniform float deploy : hint_range(0.0, 1.0) = 0.0;
/// Metres. The rule stays where it is when it grows.
uniform float high = 0.205;
const float LONG = 0.60;

void fragment() {
	float wide = smoothstep(0.0, 0.45, deploy);
	float tall = mix(0.05, 1.0, smoothstep(0.35, 1.0, deploy));
	vec2 uv = (UV - 0.5) / vec2(max(wide, 0.001), tall) + 0.5;
	if (deploy < 0.01 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		discard;
	}
	vec2 in_by = min(uv, 1.0 - uv) * vec2(LONG, high);
	float edge = 1.0 - smoothstep(0.002, 0.0045, min(in_by.x, in_by.y));
	/// A bar down the left side and a rule under the purse: how he stands is told by their colour.
	float bar = step(uv.x * LONG, 0.014);
	float rule = step(abs(uv.y * high - 0.1025), 0.0011) * step(0.05, uv.x) * step(uv.x, 0.95);
	float lit = max(max(edge * 0.8, bar), rule * 0.7);
	float row = 0.90 + 0.10 * cos((UV.y * 60.0 + TIME * 1.5) * 6.28318);
	ALBEDO = (tint.rgb * 0.07 + tint.rgb * lit * 1.5) * row;
	ALPHA = clamp(0.88 + lit, 0.0, 0.97);
}
