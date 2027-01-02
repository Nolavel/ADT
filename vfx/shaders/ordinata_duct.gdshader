shader_type spatial;
render_mode cull_disabled;
#include "res://vfx/shaders/ordinata_sky.gdshaderinc"

// Unit axis of the parked duct in the GLB, before the rig removes its cant.
// Work in the moving frame so the machining marks follow braking and yaw.
instance uniform vec2 axle_xy = vec2(0.0, 1.0);
varying vec3 part;
varying vec3 finish;
varying float sky_gain;
varying float gloss_width;
varying float lamp;

void vertex() {
	part = vec3(dot(VERTEX.xy, axle_xy.yx * vec2(1.0, -1.0)), dot(VERTEX.xy, axle_xy), VERTEX.z);
	float tag = round(COLOR.a * 255.0);
	// Cast graphite, nickel hardware and phosphor bronze. The existing rings
	// carry the same swatches on the trunnion and the stationary stator.
	bool bronze = COLOR.r > COLOR.b * 1.5;
	bool nickel = COLOR.r > 0.47;
	finish = bronze ? vec3(0.195, 0.091, 0.035) : COLOR.rgb * 0.36;
	sky_gain = nickel ? 0.105 : 0.048;
	gloss_width = 0.47;
	lamp = 0.0;
	if (tag == 10.0) {
		finish = vec3(0.036, 0.058, 0.080);
		gloss_width = 0.37;
		sky_gain = 0.086;
	} else if (tag == 11.0 || tag == 19.0) {
		finish = vec3(0.019, 0.025, 0.032);
		gloss_width = 0.51;
	} else if (tag == 12.0) {
		finish = vec3(0.062, 0.068, 0.071);
		gloss_width = 0.59;
	} else if (tag == 13.0) {
		finish = vec3(0.265, 0.234, 0.182);
		gloss_width = 0.32;
		sky_gain = 0.14;
	} else if (tag == 14.0 || tag == 18.0) {
		finish = tag == 14.0 ? vec3(0.003, 0.005, 0.007) : vec3(0.021, 0.027, 0.035);
		gloss_width = 0.74;
		sky_gain = 0.008;
	} else if (tag == 15.0) {
		finish = vec3(0.101, 0.128, 0.147);
		gloss_width = 0.33;
		sky_gain = 0.11;
	} else if (tag == 16.0) {
		finish = vec3(0.089, 0.074, 0.061);
		gloss_width = 0.56;
	} else if (tag == 17.0) {
		finish = vec3(0.385, 0.165, 0.032);
		gloss_width = 0.61;
	} else if (tag == 120.0) {
		finish = COLOR.rgb;
		lamp = 1.75;
	}
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float tag = round(COLOR.a * 255.0);
	float h = part.y;
	float aa = max(fwidth(h), 0.0001);
	float lathe = sin(3450.0 * h) * (1.0 - smoothstep(0.00045, 0.0015, aa));
	vec3 tint = finish;
	float rough = gloss_width;
	if (tag == 10.0) {
		// Recessed split lines below the turned edges of the two retaining rings.
		float lip = abs(h + 0.003);
		float seam = 1.0 - smoothstep(0.0007, 0.0017 + aa, abs(lip - 0.049));
		float bevel = 1.0 - smoothstep(0.001, 0.002 + aa, abs(lip - 0.052));
		float visible = 1.0 - smoothstep(0.002, 0.008, aa);
		tint *= 1.0 - 0.84 * seam * visible;
		tint += vec3(0.098, 0.102, 0.105) * bevel * visible;
		rough += 0.12 * smoothstep(0.01, 0.055, -h);
	} else if (tag == 15.0 || tag == 16.0) {
		// Polished intake crown. Heat tint fades into carbon at the exhaust throat.
		float radius = length(part.xz);
		if (tag == 15.0) {
			tint *= 0.42 + 0.91 * smoothstep(0.270, 0.304, radius);
		} else {
			tint = mix(vec3(0.028, 0.036, 0.055), tint, smoothstep(0.282, 0.317, radius));
		}
		rough += 0.095 * lathe;
	}

	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 3.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float up = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float ambient = (0.19 + 0.09 * up) * (1.0 - 0.65 * city_lights);
	vec3 fill = tint * ambient + reflected_sky(ray, edge) * sky_gain;
	ALBEDO = tint;
	METALLIC = tag == 14.0 ? 0.08 : 0.63;
	ROUGHNESS = rough;
	SPECULAR = 0.32;
	EMISSION = tint * lamp + (OUTPUT_IS_SRGB ? sqrt(fill) * 0.77 : fill);
}
