shader_type spatial;

// Blender vertex alpha marks enamel (0.94), lamps (<0.85), windows with somebody behind
// them (0.87) and trim (1).

#include "res://vfx/shaders/coach_window.gdshaderinc"

// Whose colour it is: the instance's own, or in a MultiMesh its custom data (HoverFleet).
instance uniform vec3 livery : source_color = vec3(0.35, 0.38, 0.42);
instance uniform bool checks = false;
instance uniform bool cruise = false;
/// Pixels a lamp is high at the least, 0 for as it is. The lamps in front and behind are
/// bars, and that far up the middle, metres (HoverShapes.BARS_AT).
uniform float least = 0.0;
uniform vec2 bars_at = vec2(0.395, 0.57);
const float BAR = 0.05;
varying vec3 local;
varying flat vec3 coat;

void vertex() {
	coat = INSTANCE_CUSTOM.a > 0.0 ? INSTANCE_CUSTOM.rgb : livery;
	local = VERTEX;
	if (cruise) { local.y -= 1.33; }
	// Not for the sun, which looks on without perspective.
	if (least > 0.0 && COLOR.a < 0.85 && VERTEX.y > 0.0 && PROJECTION_MATRIX[3][3] < 0.5) {
		float pixel = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) * 2.0
				/ (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float middle = VERTEX.z < 0.0 ? bars_at.x : bars_at.y;
		VERTEX.y = middle + (VERTEX.y - middle) * max(1.0, pixel * least / BAR);
	}
}

void fragment() {
	float footprint = length(fwidth(local.yz));
	bool enamel = COLOR.a > 0.89 && COLOR.a < 0.97;
	vec3 base = enamel ? coat : COLOR.rgb;
	if (enamel && checks && local.z > -1.122 && local.z < 1.35 && local.y > -0.897 && local.y < -0.777) {
		float tile = mod(floor(local.z / 0.06) + floor((local.y + 0.897) / 0.06), 2.0);
		float fade = smoothstep(0.02, 0.08, footprint);
		base = mix(mix(vec3(0.009), base, tile), base, fade);
	}
	float wash = sin(dot(local, vec3(3.7, 13.0, 5.1))) * 0.025;
	ALBEDO = base * (0.93 + wash);
	ROUGHNESS = enamel ? 0.35 + wash : 0.63;
	METALLIC = enamel ? 0.28 : 0.09;
	EMISSION = COLOR.a < 0.85 ? base * (1.0 - COLOR.a) * 8.0 : vec3(0.0);
	if (COLOR.a > 0.86 && COLOR.a < 0.88) {
		ALBEDO = WINDOW_GLASS;
		ROUGHNESS = 0.3;
		EMISSION = get_window_light();
	}
}
