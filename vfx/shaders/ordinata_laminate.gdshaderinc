#include "res://vfx/shaders/ordinata_sky.gdshaderinc"

// Bonded smoke glass. Light through the cabin at eye height, darker as it turns away.
void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.011, 0.028, 0.044);
	METALLIC = 0.32;
	ROUGHNESS = 0.15;
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	vec3 fill = reflected_sky(ray, edge) * (FRONT_FACING ? 0.83 : 0.12);
	EMISSION = OUTPUT_IS_SRGB ? sqrt(fill) * 0.77 : fill;
	ALPHA = FRONT_FACING ? 0.61 + edge * 0.35 : 0.13 + edge * 0.18;
}
