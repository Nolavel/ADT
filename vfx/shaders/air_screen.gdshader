shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;

// A picture in the air over a stall or a gate (core/world/on_air/air_screens.gd).

#include "res://vfx/shaders/air_notice.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.20, 0.10, 1.0);
uniform float energy = 2.4;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

void vertex() {
	// Bent a little round whoever stands before it.
	VERTEX.z += VERTEX.x * VERTEX.x * 0.16;
}

void fragment() {
	vec2 uv = FRONT_FACING ? UV : vec2(1.0 - UV.x, UV.y);
	vec2 across = dFdx(uv);
	vec2 down = dFdy(uv);
	float slip = 0.05 * step(0.975, hash(floor(TIME * 9.0)));
	uv.x = clamp(uv.x + (hash(floor(uv.y * 40.0) + floor(TIME * 24.0)) - 0.5) * slip, 0.0, 1.0);
	vec2 seen = air_notice(uv, across, down);
	float pixel = fwidth(UV.y) * 120.0;
	float row = mix(0.68 + 0.32 * cos((UV.y * 120.0 + TIME * 1.5) * 6.28318), 0.72, smoothstep(0.2, 0.6, pixel));
	vec2 edge = smoothstep(vec2(0.0), vec2(0.05, 0.08), UV) * smoothstep(vec2(0.0), vec2(0.05, 0.08), 1.0 - UV);
	vec3 light = tint.rgb * (seen.g * 0.30 + 0.05) + mix(tint.rgb, vec3(1.0), 0.45) * seen.r;
	ALBEDO = light * energy * row;
	ALPHA = edge.x * edge.y * (0.9 + 0.1 * hash(floor(TIME * 20.0)));
}
