shader_type spatial;
render_mode cull_disabled;
#include "res://vfx/shaders/ordinata_sky.gdshaderinc"

// The coach is in vehicle coordinates. Parts with moving pivots use their own zone.
// Headlamp power, rear running strip, brake circuit, hazard phase.
uniform vec4 signals = vec4(0.0);
uniform bool cabin = false;
uniform bool machinery = false;
instance uniform float guard_bottom = 1.0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

float speck(vec2 cell) {
	vec3 seed = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.x + seed.y) * seed.z);
}

float grain(vec2 uv) {
	vec2 p = floor(uv);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(uv));
	return mix(mix(speck(p), speck(p + vec2(1, 0)), f.x),
			mix(speck(p + vec2(0, 1)), speck(p + vec2(1, 1)), f.x), f.y);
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
	SPECULAR = enamel || lens || metal ? 0.43 : 0.16;
	METALLIC = enamel ? 0.51 : (metal ? 0.62 : 0.06);
	ROUGHNESS = enamel ? 0.31 : (metal ? 0.35 : (lens ? 0.18 : 0.6));
	// The exporter has no UV seam at a crease or moving grip. Work in metres
	// on each rigid part. Filter the woven pattern away before it aliases.
	vec2 surface = vec2(local_point.x + local_point.z * 0.31, local_point.y - local_point.z * 0.87);
	float pixel = length(fwidth(surface));
	if (code >= 40.0 && code <= 90.0) {
		float fine = 1.0 - smoothstep(0.0009, 0.004, pixel);
		float blot = grain(surface * 17.0);
		float tooth = fine * (grain(surface * 363.0) - 0.5);
		float wear = smoothstep(0.48, 0.91, blot + tooth * 0.37);
		if (code == 90.0) {
			float warp = abs(fract(surface.x * 48.0) - 0.5);
			float thread = cos(6.283185 * (surface.y * 187.0 + warp * 4.0));
			thread *= 1.0 - smoothstep(0.0008, 0.0026, pixel);
			tint = mix(vec3(0.102, 0.065, 0.038), vec3(0.235, 0.157, 0.084), blot);
			tint *= 1.0 + 0.22 * thread + 0.44 * tooth;
			ROUGHNESS = 0.87 + 0.085 * thread;
			SPECULAR = 0.09;
		} else if (code >= 85.0 && code <= 88.0) {
			// Local metres, centred on the holdall. Keep the weave below Nyquist.
			vec3 a = abs(local_point);
			// Two decorrelated grain fields keep the rounded shoulder from
			// stretching a single projected stain into a vertical streak.
			vec2 cross_grain = vec2(local_point.x - 0.48 * local_point.z,
					local_point.z + 0.76 * local_point.y);
			float footprint = max(pixel, length(fwidth(cross_grain)));
			float stitch = 1.0 - smoothstep(0.0008, 0.0028, footprint);
			float twill = sin(dot(cross_grain, vec2(1270.0, 1730.0))) * stitch;
			float dust = 0.5 * (blot + grain(cross_grain * 14.0 + 5.0));
			float nap = (grain(cross_grain * 235.0) - 0.5) * stitch;
			float rubbed = clamp(0.51 * dust + 0.25 * wear + 0.08 * twill + 0.17 * nap, 0.0, 1.0);
			if (code == 86.0) {
				// Binding yarns and two sand-coloured selvages on the tension straps.
				float hem = abs(abs(a.x - 0.15) - 0.018);
				float yarn = 0.5 + 0.5 * cos(local_point.z * 1930.0);
				tint = mix(vec3(0.012, 0.016, 0.018), vec3(0.045, 0.050, 0.048), dust);
				tint *= 0.86 + 0.34 * stitch * yarn;
				if (local_point.y > 0.119 && a.z < 0.104) {
					tint += vec3(0.24, 0.152, 0.074) * (1.0 - smoothstep(0.0006, 0.0016, hem)) * stitch;
				}
				ROUGHNESS = 0.76;
			} else {
				float fold = smoothstep(0.92, 1.16, length(vec3(a.x / 0.27, a.y / 0.15, a.z / 0.16)));
				float seam = smoothstep(0.0005, 0.002, abs(local_point.y + 0.049));
				float leather = code == 87.0 ? 1.0 : 1.0 - smoothstep(-0.050, -0.048, local_point.y);
				vec3 fabric = mix(vec3(0.023, 0.042, 0.032), vec3(0.115, 0.129, 0.070), rubbed);
				if (code == 88.0) {
					fabric *= 0.62;
				}
				vec3 hide = mix(vec3(0.022, 0.012, 0.008), vec3(0.161, 0.074, 0.029), rubbed * fold);
				tint = mix(fabric, hide, leather) * (0.56 + 0.44 * seam);
				tint += vec3(0.046, 0.041, 0.023) * fold * rubbed;
				float run = (local_point.x + local_point.z) * 169.0;
				float row = min(abs(local_point.y + 0.055), abs(local_point.y + 0.061));
				tint += vec3(0.34, 0.24, 0.10) * stitch * (1.0 - smoothstep(0.0003, 0.0012, row))
						* smoothstep(-0.7, 0.2, cos(6.283185 * run));
				tint *= 1.0 + 0.24 * tooth + 0.35 * nap + 0.07 * twill;
				ROUGHNESS = 0.86 - 0.20 * rubbed - 0.19 * leather + 0.06 * twill;
			}
		} else if (code == 70.0 || code == 80.0) {
			// Saddle hide on the grips, dark vinyl bolsters, polished high spots.
			bool grip = code == 70.0;
			tint = grip ? vec3(0.116, 0.047, 0.024) : vec3(0.030, 0.040, 0.052);
			tint *= 0.80 + 0.66 * tooth + 0.45 * wear;
			ROUGHNESS = 0.68 - 0.30 * wear + tooth * 0.23;
			SPECULAR = 0.30;
		} else if (guard_bottom < 0.0 && code == 40.0) {
			// The rolled lower edge remains exposed when the next strip nests.
			float h = local_point.y - guard_bottom;
			float lip = 1.0 - smoothstep(0.003, 0.007, abs(h - 0.008));
			float grime = smoothstep(0.009, 0.029, h);
			tint = mix(vec3(0.026, 0.035, 0.044), vec3(0.006, 0.010, 0.013), grime);
			tint += vec3(0.054, 0.062, 0.068) * lip * (0.68 + 0.4 * wear);
			ROUGHNESS = 0.79 - 0.31 * lip;
		} else if (code == 60.0) {
			float fleck = smoothstep(0.67, 0.94, wear * 0.56 + tooth);
			tint = mix(tint * (0.72 + 0.45 * blot), vec3(0.31, 0.25, 0.17), fleck);
			METALLIC = 0.47 + 0.4 * fleck;
			ROUGHNESS = 0.52 - 0.22 * fleck + 0.26 * tooth;
		} else {
			tint *= 0.82 + 0.41 * wear + 0.36 * tooth;
			ROUGHNESS = code == 40.0 ? 0.83 : 0.53 - 0.25 * wear;
		}
	}
	ALBEDO = tint;
	CLEARCOAT = enamel ? 0.42 : 0.0;
	CLEARCOAT_ROUGHNESS = 0.2;
	float power = code == 120.0 ? 1.75 : 0.0;
	if (code == 140.0 || code == 160.0) {
		bool rear = code == 160.0;
		bool flasher = rear ? abs(local_point.x) > 0.75 : local_point.y < 0.51;
		if (flasher && signals.w < -0.5) {
			power = 0.0;
		} else if (flasher && signals.w > 0.5) {
			tint = vec3(1.0, 0.165, 0.003);
			power = OUTPUT_IS_SRGB ? 1.95 : 6.2;
		} else if (rear) {
			tint = vec3(1.0, 0.005, 0.002);
			power = (OUTPUT_IS_SRGB ? 0.51 : 0.79) * signals.y + (OUTPUT_IS_SRGB ? 2.6 : 8.0) * signals.z;
		} else {
			power = signals.x;
		}
		ALBEDO = tint * 0.14;
	}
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
	if (cabin || (code >= 70.0 && code <= 90.0)) {
		// Cool window bounce on seat tops, warm spill from the two CRTs on trim.
		float light = clamp(0.48 + 0.44 * up + 0.23 * edge, 0.0, 1.0);
		bounce += (0.13 * sqrt(tint) + 0.30 * tint) * vec3(0.69, 0.89, 1.0) * light * day;
		bounce *= 0.64 + 0.36 * light;
		if (code == 90.0) {
			bounce += tint * (0.33 + 0.46 * edge);
		}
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
	// Reflected light close to the flush rear ribbon. Its centreline follows
	// the rear haunches in Coach space rather than a screen-space halo.
	if (local_point.z > 1.76 && side < 1.03 && !cabin && !machinery) {
		float u = side * side;
		float stripe = 0.5752 + u * (0.0497 - 0.0036 * u);
		float depth = 2.2877 - u * (0.3296 + 0.132 * u);
		float rim = abs(local_point.y - stripe);
		float body = (1.0 - smoothstep(0.02, 0.085, abs(local_point.z - depth))) * (1.0 - smoothstep(0.97, 1.03, side));
		float amber = max(signals.w, 0.0) * smoothstep(0.74, 0.77, side);
		vec3 spill = mix(vec3(1.0, 0.006, 0.002) * (0.015 * signals.y + 0.74 * signals.z),
				vec3(0.76, 0.187, 0.002), amber);
		if (signals.w < -0.5 && side > 0.75) spill = vec3(0.0);
		bounce += spill * body * (exp(-rim * 83.0) + 0.14 * exp(-rim * 24.0));
	}
	// The Compatibility framebuffer takes sRGB. The authored reflection is linear.
	vec3 fill = bounce + sheen;
	EMISSION = tint * power + (OUTPUT_IS_SRGB ? sqrt(fill) * 0.77 : fill);
}
