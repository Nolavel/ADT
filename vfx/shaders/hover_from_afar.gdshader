shader_type spatial;

// A hover from afar that somebody puts in its place (AirTraffic), many to a MultiMesh.
// INSTANCE_CUSTOM is its livery.

#include "res://vfx/shaders/hover_from_afar.gdshaderinc"

varying vec3 livery;

void vertex() {
	// The sun looks on without perspective, and lamps throw no shadow.
	bool is_sun = PROJECTION_MATRIX[3][3] > 0.5;
	float pixel = is_sun ? 0.0 : distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) * 2.0
			/ (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	VERTEX = grow_lamp(VERTEX, COLOR, UV, UV2, pixel);
	livery = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	ALBEDO = get_paint(COLOR, livery);
	ROUGHNESS = 0.55;
	EMISSION = get_light(COLOR);
}
