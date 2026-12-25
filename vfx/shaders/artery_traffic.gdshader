shader_type spatial;

// The hovers on the arteries (world/ways/artery_traffic.gd), one instance for one of
// them. Nobody moves them: artery_flight.gdshaderinc.

#include "res://vfx/shaders/artery_flight.gdshaderinc"
#include "res://vfx/shaders/hover_from_afar.gdshaderinc"

/// HoverShapes: below and in the Manifold, and in the Glare.
uniform vec3 liveries[10] : source_color;
uniform vec3 liveries_high[5] : source_color;

varying vec3 livery;

void vertex() {
	Flight f = find_flight(INSTANCE_CUSTOM);
	float pixel = distance(f.at, CAMERA_POSITION_WORLD) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec3 local = f.kind == CAR ? CUSTOM0.xyz : f.kind == VAN ? CUSTOM2.xyz : VERTEX;
	local += grow_lamp(VERTEX, COLOR, UV, UV2, pixel);
	vec3 facing = f.kind == CAR ? CUSTOM1.xyz : f.kind == VAN ? CUSTOM3.xyz : NORMAL;
	VERTEX = f.is_there ? f.at + f.right * local.x + f.up * local.y - f.ahead * local.z : vec3(0.0);
	NORMAL = normalize(f.right * facing.x + f.up * facing.y - f.ahead * facing.z);
	COLOR.r = f.kind == CAR ? CUSTOM0.w : f.kind == VAN ? CUSTOM2.w : COLOR.r;

	int tone = int(dice(f.departure, f.first + 13) * 10.0);
	// As in ArteryTraffic._look_at().
	livery = f.is_high ? liveries_high[tone % 5] : liveries[tone % 10];
}

void fragment() {
	ALBEDO = get_paint(COLOR, livery);
	ROUGHNESS = 0.55;
	EMISSION = get_light(COLOR);
}
