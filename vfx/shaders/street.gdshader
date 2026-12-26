shader_type spatial;

// The stone of a street on the ground (world/ways/street_builder.gd).
//   UV     across and along, metres. On a wall UV.x is the height over its foot
//   UV2.x  which part of it: the zones of StreetBuilder
//   UV2.y  half the width of the slabs, or how tall the wall is
// Nothing here is a texture. Joints fade out before they shimmer.

const int SLAB = 0;
const int KERB = 1;
const int DITCH = 2;
const int WALL = 3;
const int COPING = 4;
const int EARTH = 5;
const int GRATING = 6;

uniform vec3 slab : source_color = vec3(0.335, 0.345, 0.345);
uniform vec3 kerb : source_color = vec3(0.43, 0.43, 0.415);
uniform vec3 masonry : source_color = vec3(0.262, 0.286, 0.298);
uniform vec3 steel : source_color = vec3(0.235, 0.275, 0.30);
uniform vec3 moss : source_color = vec3(0.12, 0.16, 0.085);
uniform vec3 mud : source_color = vec3(0.085, 0.092, 0.085);
uniform vec3 rust : source_color = vec3(0.26, 0.115, 0.055);
/// Metres from drain to drain in the gutter, from cover to cover in the middle, and from pipe to
/// pipe in a wall (RIB_STEP of StreetBuilder).
uniform float drains = 14.0;
uniform float covers = 38.0;
uniform float pipes = 5.0;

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

/// How far from the joints of stones of that size, metres, and which stone it is.
vec3 lay(vec2 p, vec2 size) {
	vec2 cell = p / size;
	cell.y += 0.5 * mod(floor(cell.x), 2.0);
	vec2 joint = (0.5 - abs(fract(cell) - 0.5)) * size;
	return vec3(floor(cell), min(joint.x, joint.y));
}

void fragment() {
	int zone = int(UV2.x + 0.5);
	vec2 p = UV;
	float pixel = max(max(fwidth(p.x), fwidth(p.y)), 1e-4);
	float detail = 1.0 - smoothstep(0.02, 0.22, pixel);
	float broad = wash(p * vec2(0.33, 0.12) + 7.0);
	vec3 color;
	float rough = 0.85;
	float metal = 0.0;
	if (zone == SLAB) {
		float to_kerb = UV2.y - p.x;
		// A gutter of small setts beside the kerb.
		bool is_gutter = to_kerb < 0.36;
		vec3 stone = is_gutter ? lay(vec2(to_kerb, p.y), vec2(0.18, 0.27)) : lay(p + vec2(0.0, sign(p.x) * 0.0), vec2(0.86, 1.18));
		float shade = patch_id(stone.xy + (is_gutter ? 71.0 : 0.0));
		color = slab * (is_gutter ? 0.62 + 0.2 * shade : 0.72 + 0.24 * shade + 0.20 * broad);
		color *= 1.0 - 0.55 * detail * (1.0 - smoothstep(0.008, 0.028, stone.z));
		float wet = 0.75 * smoothstep(0.66, 0.80, wash(p * vec2(0.6, 0.30) + 51.0));
		wet = max(wet, smoothstep(0.55, 0.0, to_kerb) * smoothstep(0.35, 0.7, wash(vec2(p.y * 0.22, 3.0))));
		rough = mix(0.84, 0.2, wet);
		color *= 1.0 - 0.28 * wet;
		// Down to the ditch, under the kerb.
		vec2 drain = vec2(to_kerb - 0.18, (fract(p.y / drains) - 0.5) * drains);
		vec2 off = abs(drain) - vec2(0.15, 0.36);
		if (max(off.x, off.y) < 0.0) {
			float bar = smoothstep(0.30, 0.42, abs(fract(drain.y / 0.09) - 0.5));
			color = mix(steel * 0.45, mix(vec3(0.012), steel, bar), detail);
			rough = 0.5;
		}
		// A cover in the middle, with a ring round it.
		vec2 cover = vec2(p.x - 1.15, (fract(p.y / covers + 0.37) - 0.5) * covers);
		float ring = length(cover);
		if (ring < 0.46) {
			vec2 stud = abs(fract(cover / 0.11) - 0.5);
			color = steel * (0.62 + 0.5 * detail * step(0.30, max(stud.x, stud.y)));
			color = mix(color, rust, 0.35 * wash(cover * 6.0 + floor(p.y / covers)));
			color *= 1.0 - 0.75 * smoothstep(0.03, 0.012, abs(ring - 0.38));
			rough = 0.48;
		}
	} else if (zone == KERB || zone == COPING) {
		float along = p.y / (zone == KERB ? 1.25 : 1.8);
		float joint = (0.5 - abs(fract(along) - 0.5)) * (zone == KERB ? 1.25 : 1.8);
		color = kerb * (zone == KERB ? 1.0 : 0.80) * (0.76 + 0.22 * patch_id(vec2(floor(along), 3.0)) + 0.16 * wash(p * vec2(3.0, 0.7)));
		color *= 1.0 - 0.6 * detail * (1.0 - smoothstep(0.006, 0.026, joint));
		if (zone == COPING) {
			color = mix(color, moss, 0.75 * smoothstep(0.48, 0.72, wash(p * vec2(2.2, 0.55) + 19.0) + 0.35 * smoothstep(0.1, 0.5, p.x)));
		} else if (p.x < 0.0) {
			// The mouth of a drain.
			vec2 mouth = vec2(p.x + 0.045, (fract(p.y / drains) - 0.5) * drains);
			color = mix(color * 0.72, vec3(0.01), step(abs(mouth.y), 0.34) * step(-0.028, mouth.x));
		}
	} else if (zone == DITCH) {
		float joint = (0.5 - abs(fract(p.y / 2.5) - 0.5)) * 2.5;
		color = masonry * (1.05 + 0.35 * wash(p * vec2(2.4, 0.5) + 13.0));
		color *= 1.0 - 0.6 * detail * (1.0 - smoothstep(0.008, 0.03, joint));
		// Slime up to where the water stands after rain.
		float slime = 1.0 - smoothstep(0.10, 0.26 + 0.12 * wash(vec2(p.y * 1.3, 5.0)), p.x);
		color = mix(color, mix(mud, moss, wash(p * vec2(1.0, 0.8) + 31.0)), 0.85 * slime);
		rough = mix(0.8, 0.3, slime);
	} else if (zone == WALL) {
		vec3 stone = lay(p, vec2(0.52, 1.42));
		float shade = patch_id(stone.xy + 17.0);
		color = masonry * (0.70 + 0.34 * shade + 0.22 * wash(p * vec2(1.1, 0.4) + 3.0));
		color *= 1.0 - 0.6 * detail * (1.0 - smoothstep(0.012, 0.036, stone.z));
		// Soot from the top, moss from the foot, rust under the pipes.
		float down = UV2.y - p.x;
		color *= 1.0 - 0.38 * smoothstep(0.75, 0.0, down) * smoothstep(0.3, 0.7, wash(vec2(p.y * 1.7, p.x * 0.35)));
		color = mix(color, moss, 0.7 * smoothstep(0.55, 0.0, p.x) * smoothstep(0.35, 0.7, wash(p * vec2(1.6, 0.6) + 43.0)));
		float beside = abs((fract(p.y / pipes - 0.5) - 0.5) * pipes);
		if (UV2.y > 1.4) {
			float streak = smoothstep(0.17, 0.02, beside + 0.06 * wash(vec2(p.x * 5.0, floor(p.y / pipes)))) * smoothstep(0.72, 0.62, p.x);
			color = mix(color, rust * 0.7, 0.8 * streak);
			rough = mix(rough, 0.3, streak);
		}
	} else if (zone == EARTH) {
		color = mix(mud * 1.5, moss, wash(p * vec2(4.0, 1.4)));
	} else {
		// Bars with daylight between them, or what is left of it down there.
		float bar = smoothstep(0.16, 0.24, abs(fract(p.x / 0.075) - 0.5));
		float cross = smoothstep(0.46, 0.485, abs(fract(p.y / 0.5) - 0.5));
		vec3 plate = steel * (0.80 + 0.3 * wash(p * vec2(1.0, 0.8)));
		plate = mix(plate, rust, 0.45 * smoothstep(0.5, 0.8, wash(p * 1.6 + 11.0)));
		color = mix(plate * 0.55, mix(vec3(0.014, 0.018, 0.018), plate, max(bar, cross)), 1.0 - smoothstep(0.004, 0.03, pixel));
		rough = 0.5;
		metal = 0.25;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.4;
}
