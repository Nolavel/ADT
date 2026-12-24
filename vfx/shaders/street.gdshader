shader_type spatial;

// Asphalt, kerbs and slabs of a street (world/street/street_builder.gd), all from
// where on the street a point is:
//   UV     metres to the right of its middle and along it
//   UV2.x  0 road, 1 kerb, 2 walkway, 3 the side below it
// Nothing here is a texture. Marks and joints fade out before they shimmer.

const int MAX_CROSSINGS = 24;

uniform float road_half = 4.6;
/// Metres along the street of every zebra crossing.
uniform float crossings[MAX_CROSSINGS];
uniform int crossing_count = 0;

uniform vec3 asphalt : source_color = vec3(0.33, 0.34, 0.355);
uniform vec3 slab : source_color = vec3(0.47, 0.485, 0.50);
uniform vec3 amber : source_color = vec3(0.83, 0.60, 0.24);
uniform vec3 chalk : source_color = vec3(0.68, 0.66, 0.60);

float patch_id(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(patch_id(i), patch_id(i + vec2(1.0, 0.0)), f.x),
			mix(patch_id(i + vec2(0.0, 1.0)), patch_id(i + 1.0), f.x), f.y);
}

/// How much of a pixel of this width lies within `half_width` of a line.
float line(float away, float half_width, float pixel) {
	return clamp((half_width - abs(away)) / max(pixel, 1e-4) + 0.5, 0.0, 1.0)
			* min(half_width * 2.0 / max(pixel, 1e-4), 1.0);
}

void fragment() {
	vec2 p = UV;
	vec2 pixel = max(fwidth(p), vec2(1e-4));
	float detail = 1.0 - smoothstep(0.02, 0.25, max(pixel.x, pixel.y));
	float broad = wash(p * vec2(0.33, 0.12) + 7.0);
	float drag = wash(p * vec2(5.0, 1.6) + broad * 2.0);
	float grit = wash(p * 14.0);
	int zone = int(UV2.x + 0.5);

	vec3 color = asphalt;
	float rough = 0.88;
	float wet = 0.0;
	if (zone == 0) {
		color *= 0.82 + 0.30 * broad + 0.10 * (grit - 0.5) * detail;
		// Repairs: darker rectangles with a tarred edge.
		vec2 plot = vec2(floor((p.x + road_half) / 2.3), floor(p.y / 5.5));
		float repaired = step(0.80, patch_id(plot + 3.0));
		color *= 1.0 - 0.22 * repaired;
		// Where the wheels would be nobody has any, but dust gathers between lanes.
		float lane = abs(abs(p.x) - road_half * 0.5);
		color *= 1.0 - 0.10 * smoothstep(1.4, 0.4, lane);
		float worn = smoothstep(0.18, 0.62, drag * 0.6 + broad * 0.4);
		float middle = line(p.x, 0.075, pixel.x) * smoothstep(0.02, 0.05, abs(fract(p.y / 9.0) - 0.5) - 0.24);
		float edge = line(abs(p.x) - road_half + 0.32, 0.055, pixel.x);
		float zebra = 0.0;
		for (int i = 0; i < crossing_count; i++) {
			float bars = line(fract(p.x / 1.1) * 1.1 - 0.55, 0.28, pixel.x);
			zebra = max(zebra, bars * line(p.y - crossings[i], 1.7, pixel.y));
		}
		middle *= 1.0 - step(0.001, zebra);
		color = mix(color, amber, middle * mix(0.45, 0.95, worn));
		color = mix(color, chalk, max(edge * 0.55, zebra * 0.85) * mix(0.35, 1.0, worn));
		// Water stands along the kerbs and in the hollows.
		float gutter = smoothstep(road_half - 1.2, road_half, abs(p.x));
		wet = smoothstep(0.60, 0.70, wash(p * vec2(0.55, 0.16) + 31.0) * 0.8 + 0.34 * gutter);
		rough = mix(0.86 - 0.10 * drag, 0.12, wet);
	} else if (zone == 1) {
		color = slab * (0.86 + 0.25 * drag);
		color *= 1.0 - 0.5 * line(fract(p.y / 1.2) - 0.5, 0.012, pixel.y / 1.2) * detail;
		rough = 0.8;
	} else if (zone == 2) {
		vec2 cell = vec2((abs(p.x) - road_half) / 1.05, p.y / 1.05);
		cell.y += 0.5 * mod(floor(cell.x), 2.0);
		vec2 edge = abs(fract(cell) - 0.5);
		float shade = patch_id(floor(cell));
		color = slab * (0.62 + 0.22 * shade + 0.16 * broad);
		color *= 1.0 - 0.45 * detail * smoothstep(0.475, 0.5, max(edge.x, edge.y));
		color *= 1.0 - 0.25 * smoothstep(0.62, 0.78, wash(p * vec2(1.3, 0.8) + 11.0));
		wet = 0.7 * smoothstep(0.70, 0.80, wash(p * vec2(0.7, 0.35) + 51.0));
		rough = mix(0.84, 0.2, wet);
	} else {
		color = slab * 0.55 * (0.8 + 0.3 * drag);
	}
	ALBEDO = color * (1.0 - 0.42 * wet);
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, 0.6, wet);
	METALLIC = 0.0;
}
