shader_type spatial;
render_mode cull_disabled;
#include "res://vfx/shaders/ordinata_sky.gdshaderinc"

// The coach is in vehicle coordinates. Parts with moving pivots use their own zone.
uniform bool cabin = false;
uniform bool machinery = false;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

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
	float day = 1.0 - 0.68 * city_lights;
	vec3 bounce = tint * mix(0.14, 0.48, up * 0.5 + 0.5) * day;
	vec3 sheen = reflected_sky(ray, edge) * (enamel ? 0.82 : (metal ? 0.28 : 0.0));
	// Broad return from ice and concrete, kept below the horizon. This preserves
	// the moving horizon line instead of raising the black point of the whole city.
	float low = smoothstep(0.02, 0.46, -ray.y);
	if (enamel) {
		sheen += vec3(0.034, 0.062, 0.090) * day * low * (0.54 + 1.24 * edge);
		// The nearly vertical sill misses the horizon at standing height.
		float belt = 1.0 - smoothstep(0.18, 0.58, local_point.y);
		sheen += vec3(0.017, 0.033, 0.054) * day * belt * (0.5 + 0.5 * up + edge);
	}
	float side = abs(local_point.x);
	float station = abs(local_point.z + 0.017);
	bool well = side > 0.645 && abs(station - 1.397) < 0.452 && local_point.y < 0.80;
	if (cabin) {
		// Cool window bounce on seat tops, warm spill from the two CRTs on trim.
		float light = clamp(0.48 + 0.44 * up + 0.23 * edge, 0.0, 1.0);
		bounce += (0.16 * sqrt(tint) + 0.38 * tint) * vec3(0.69, 0.89, 1.0) * light * day;
		bounce += vec3(0.063, 0.036, 0.016) * (0.46 + 0.54 * city_lights)
				* (0.24 + 0.76 * light) * (0.22 + sqrt(tint));
	} else if (machinery || (well && !enamel)) {
		// A grazing return on the blind wall separates the radial web from its liner.
		float wrap = clamp(0.42 + 0.30 * up + 0.36 * edge + 0.15 * low, 0.1, 1.0);
		bounce += (sqrt(tint) * 0.25 + vec3(0.012)) * vec3(0.71, 0.85, 1.0) * wrap * day;
	} else if (code == 255.0 && local_point.z < -1.80) {
		// The recessed rubber vanes get a thin return on the exposed lip.
		// Shade the pocket back down with depth so its opening stays legible.
		float lip = smoothstep(1.84, 2.28, -local_point.z);
		float catch_light = clamp(0.32 + 0.50 * up + 0.63 * edge + 0.14 * low, 0.08, 1.0);
		bounce += vec3(0.045, 0.080, 0.122) * day * lip * catch_light;
	}
	// The Compatibility framebuffer takes sRGB. The authored reflection is linear.
	vec3 fill = bounce + sheen;
	EMISSION = tint * power + (OUTPUT_IS_SRGB ? sqrt(fill) * 0.77 : fill);
}
