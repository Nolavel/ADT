shader_type spatial;
render_mode cull_disabled;
#include "res://vfx/shaders/ordinata_sky.gdshaderinc"

// The alpha byte is a finish tag baked by tools/coachwork/ordinata.py.
// The panel colour and trim travel with the vertices, including both leaves.
void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float code = round(COLOR.a * 255.0);
	bool enamel = code == 240.0;
	bool metal = code == 220.0;
	bool lens = code == 200.0;
	vec3 tint = COLOR.rgb;
	ALBEDO = tint;
	SPECULAR = enamel || lens || metal ? 0.43 : 0.16;
	METALLIC = enamel ? 0.51 : (metal ? 0.62 : 0.06);
	ROUGHNESS = enamel ? 0.31 : (metal ? 0.35 : (lens ? 0.18 : 0.6));
	CLEARCOAT = enamel ? 0.42 : 0.0;
	CLEARCOAT_ROUGHNESS = 0.2;
	float power = code == 140.0 ? 5.5 : (code == 160.0 ? 4.6 : (code == 120.0 ? 1.75 : 0.0));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float edge = pow(1.0 - facing, 3.0);
	vec3 bounce = tint * mix(0.14, 0.48, up * 0.5 + 0.5) * (1.0 - 0.7 * city_lights);
	vec3 sheen = reflected_sky(ray, edge) * (enamel ? 0.82 : (metal ? 0.28 : 0.0));
	// The Compatibility framebuffer takes sRGB. The authored reflection is linear.
	vec3 fill = bounce + sheen;
	EMISSION = tint * power + (OUTPUT_IS_SRGB ? sqrt(fill) * 0.77 : fill);
}
