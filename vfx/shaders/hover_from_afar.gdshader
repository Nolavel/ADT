shader_type spatial;

// A hover from afar that somebody puts in its place (AirTraffic), many to a MultiMesh.
// INSTANCE_CUSTOM is its livery, and half the number of its kind.

#include "res://vfx/shaders/hover_from_afar.gdshaderinc"

varying vec3 livery;

void vertex() {
	// The sun looks on without perspective, and lamps throw no shadow.
	bool is_sun = PROJECTION_MATRIX[3][3] > 0.5;
	float pixel = is_sun ? 0.0 : distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) * 2.0
			/ (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	int kind = int(INSTANCE_CUSTOM.a * 2.0 + 0.5);
	vec3 grown = grow_lamp(VERTEX, COLOR, UV, UV2, pixel);
	VERTEX = (kind == CAR ? CUSTOM0.xyz : kind == VAN ? CUSTOM2.xyz : VERTEX) + grown;
	NORMAL = kind == CAR ? CUSTOM1.xyz : kind == VAN ? CUSTOM3.xyz : NORMAL;
	COLOR.r = kind == CAR ? CUSTOM0.w : kind == VAN ? CUSTOM2.w : COLOR.r;
	livery = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	ALBEDO = get_paint(COLOR, livery);
	ROUGHNESS = 0.55;
	EMISSION = get_light(COLOR);
}
