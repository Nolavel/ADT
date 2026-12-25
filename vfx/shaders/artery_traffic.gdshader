shader_type spatial;

// The hovers on the arteries (world/ways/artery_traffic.gd), one instance for one of
// them. Nobody moves them: artery_flight.gdshaderinc.

#include "res://vfx/shaders/artery_flight.gdshaderinc"
#include "res://vfx/shaders/hover_from_afar.gdshaderinc"

/// Of a car, a van and a truck, by the size of the mesh (HoverShapes.FROM_AFAR).
uniform vec3 sizes[3];
/// HoverShapes: below and in the Manifold, and in the Glare.
uniform vec3 liveries[10] : source_color;
uniform vec3 liveries_high[5] : source_color;
/// Who sets out from above that is somebody of the Glare, metres.
uniform float glare = 2500.0;

varying vec3 livery;

void vertex() {
	Flight f = find_flight(INSTANCE_CUSTOM);
	// Who they are goes by where they set out from, or they would change on the way up. The
	// same sum as in ArteryTraffic._look_at().
	float kind = dice(f.departure, f.first + 7);
	bool is_high = where(f.first, 1, 0).y > glare;
	bool is_car = kind < 0.62 || is_high;
	float pixel = distance(f.at, CAMERA_POSITION_WORLD) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec3 local = is_car ? CUSTOM0.xyz : VERTEX;
	local = (local + grow_lamp(VERTEX, COLOR, UV, UV2, pixel)) * sizes[is_car ? 0 : kind < 0.85 ? 1 : 2];
	vec3 facing = is_car ? CUSTOM1.xyz : NORMAL;
	VERTEX = f.is_there ? f.at + f.right * local.x + f.up * local.y - f.ahead * local.z : vec3(0.0);
	NORMAL = normalize(f.right * facing.x + f.up * facing.y - f.ahead * facing.z);
	COLOR.r = is_car ? CUSTOM0.w : COLOR.r;

	int tone = int(dice(f.departure, f.first + 13) * 10.0);
	livery = is_high ? liveries_high[tone % 5] : liveries[tone % 10];
}

void fragment() {
	ALBEDO = get_paint(COLOR, livery);
	ROUGHNESS = 0.55;
	EMISSION = get_light(COLOR);
}
