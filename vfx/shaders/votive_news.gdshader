shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, blend_mix, shadows_disabled;

// What the player's own Votive throws up when the city has begun to look for him (votive_news.gd).

#include "res://vfx/shaders/air_notice.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.17, 0.09, 1.0);
/// Out of a line across, 0 to 1.
uniform float deploy : hint_range(0.0, 1.0) = 0.0;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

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
	vec2 across = dFdx(uv);
	vec2 down = dFdy(uv);
	float shakes = 0.10 * (1.0 - smoothstep(0.7, 1.0, deploy)) + 0.03 * step(0.97, hash(floor(TIME * 9.0)));
	uv.x = clamp(uv.x + (hash(floor(uv.y * 34.0) + floor(TIME * 24.0)) - 0.5) * shakes, 0.0, 1.0);
	vec2 seen = air_notice(uv, across, down);
	float row = 0.86 + 0.14 * cos((UV.y * 90.0 + TIME * 1.5) * 6.28318);
	ALBEDO = (tint.rgb * (0.16 + seen.g * 0.55) + mix(tint.rgb, vec3(1.0), 0.55) * seen.r * 1.5) * row;
	ALPHA = clamp(0.62 + seen.r, 0.0, 0.96);
}
