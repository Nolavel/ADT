shader_type spatial;

// Day and night share the same finish on streamed and silhouette meshes.
// Inspection exposes the original streaming colours by day. At dusk the
// clock takes over the lamps and windows, including in inspection mode.
//
// What a face is, the mesh says (tools/city_generator/city_layout.gd):
//   UV       metres along the face and up from the foot of its box
//   UV2      width and height of the face, metres
//   COLOR.r  what is built there, FACE_* below
//
// THE LOWER, THE DARKER (docs/core_loop.md 10): the bottom is not watched
// because it is not counted. Down there few windows, sodium and tungsten; at the
// top most of them, cold white, all night long.

const int FACE_WALL = 1;       // windows
const int FACE_BAND = 2;       // machinery between two masses and spires, lit from their foot
const int FACE_PILING = 3;     // under a tower on the ice
const int FACE_UNDERSIDE = 4;  // the deck seen from below, with lamps
const int FACE_PORTAL = 5;     // inside a way through a tower: UV along it and up
const int FACE_RIM = 6;        // the frame round the mouth of one

// Extra faces are built once per shell, sharing this same surface.
const int FACE_STEEL = 7;
const int FACE_OXIDE = 8;
const int FACE_SCREEN = 9;
const int FACE_GLASS = 10;
const int FACE_TRANSFER = 11;
// Baked Maruyama upper works only.
const int FACE_PRECAST = 12;
const int FACE_COPPER = 13;
const int FACE_LOUVRE = 14;
const int FACE_HATCH = 15;
const int FACE_DIFFUSER = 16;
const int FACE_WARNING = 17;
const int FACE_STENCIL = 18;
const int FACE_TREAD = 19;
const int FACE_TOOL_STEEL = 20;
const int FACE_REPAIR = 21;
const int FACE_SUMP = 22;

const float BAY = 4.0;
const float STOREY = 4.0;
/// One dark or crowded part of a facade, in bays and storeys.
const vec2 QUARTER = vec2(5.0, 6.0);
/// The pane inside its bay and storey.
const vec2 PANE_FROM = vec2(0.17, 0.28);
const vec2 PANE_TO = vec2(0.83, 0.80);

/// 0 by day, 1 when most people are at home. EnvironmentLightingSystem sets it.
global uniform float city_lights;

uniform bool show_streaming = false;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 night_wall : source_color = vec3(0.17, 0.18, 0.21);

group_uniforms windows;
/// Share of lit windows on the ground and at the top of the city.
uniform float share_low : hint_range(0.0, 1.0) = 0.20;
uniform float share_high : hint_range(0.0, 1.0) = 0.70;
uniform float window_energy : hint_range(0.0, 4.0) = 1.1;
/// How much brighter windows get from 1 to 3 km away, or the fog puts the
/// skyline out.
uniform float window_carry : hint_range(0.0, 4.0) = 1.5;
uniform vec3 sodium : source_color = vec3(1.0, 0.66, 0.30);
uniform vec3 tungsten : source_color = vec3(1.0, 0.84, 0.62);
uniform vec3 fluorescent : source_color = vec3(0.80, 0.96, 0.86);
uniform vec3 cold_white : source_color = vec3(0.80, 0.93, 1.0);

group_uniforms structure;
uniform float structure_energy : hint_range(0.0, 4.0) = 0.7;

// Flat, all of them: an interpolated constant differs from pixel to pixel in its
// last bits, and a hash makes that a torn window.
varying flat int face;
varying flat vec2 extent;
varying flat float foot;   // world height of the foot of the face
varying flat float tower;  // 0..1, one for the whole tower
varying flat float family;
varying flat float district;
varying flat float exposed;
varying flat float seed;   // one for the face

float hash(vec2 p, float salt) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973) + salt);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

/// How much of a pixel `width` wide around `at` lies between `from` and `to`.
vec2 covered(vec2 at, vec2 width, vec2 from, vec2 to) {
	return clamp((min(at + width * 0.5, to) - max(at - width * 0.5, from)) / width, 0.0, 1.0);
}

/// 0 on the ground, 1 at the top of the city.
float highness(float altitude) {
	return smoothstep(500.0, 2800.0, altitude);
}

/// How much of a height belongs to the Manifold and to the Glare; what is left is Doggerland. The same numbers
/// as WorldSystems.STRATUM_*_TOP: the soot ends where the smog does.
vec2 stratum(float altitude) {
	return vec2(smoothstep(960.0, 1060.0, altitude) * (1.0 - smoothstep(2440.0, 2540.0, altitude)),
			smoothstep(2440.0, 2540.0, altitude));
}

/// Up close a window is a room: brighter under the ceiling lamp, a bar down the
/// middle, and in every third the blind is half down. `at` is 0..1 in the pane.
float room(vec2 at, vec2 pixel, float blind) {
	float light = mix(0.7, 1.3, at.y);
	light *= at.y > 1.35 - blind ? 0.4 : 1.0;
	light *= smoothstep(0.02, 0.03 + pixel.x, abs(at.x - 0.5));
	return mix(light, 1.0, smoothstep(0.04, 0.16, max(pixel.x, pixel.y)));
}

/// The windows with `scale` bays and storeys drawn as one, and that one is the
/// first of them: coming closer it shrinks to its own place, and its neighbours
/// appear round it.
vec3 windows_at(vec2 grid, vec2 pixel, vec2 scale, float dusk) {
	vec2 window = floor(grid / scale) * scale;
	float high = highness(foot + window.y * STOREY);
	// The top of the city does not go to bed.
	float awake = mix(city_lights, dusk, high);
	float quarter = hash(floor(window / QUARTER), seed);
	float crowd = mix(smoothstep(0.10, 0.90, quarter) * 1.9, 0.75 + 0.5 * quarter, high);
	float share = mix(share_low, share_high, high) * awake * mix(0.55, 1.25, tower) * crowd;

	// Flats light up one by one, offices by the floor, stairs from top to bottom.
	float kind = fract(tower * 7.31);
	vec2 unit = kind < 0.5 ? window : kind < 0.8 ? vec2(0.0, window.y) : vec2(window.x, floor(window.y / 9.0));
	float tone = hash(unit + 71.0, seed);
	float lit = step(hash(unit + 17.0, seed), share) * mix(0.45, 1.0, tone);

	vec3 warm = mix(sodium, tungsten, tone);
	vec3 cold = mix(fluorescent, cold_white, tone);
	vec2 at = fract(grid / scale);
	vec2 pane = covered(at, pixel / scale, PANE_FROM, PANE_TO);
	lit *= pane.x * pane.y * room((at - PANE_FROM) / (PANE_TO - PANE_FROM), pixel, hash(window + 43.0, seed));
	return mix(warm, cold, step(1.0 - high, fract(tone * 9.7 + quarter))) * lit;
}

vec3 windows(vec2 at, float dusk) {
	float bays = floor(extent.x / BAY + 0.01);
	vec2 grid = vec2((at.x - (extent.x - bays * BAY) * 0.5) / BAY, at.y / STOREY);
	// The corners stay dark, so the mass keeps its edges.
	if (grid.x < 1.0 || grid.x > bays - 1.0 || grid.y > extent.y / STOREY - 2.0) {
		return vec3(0.0);
	}
	vec2 pixel = max(fwidth(grid), vec2(1e-4));
	// From afar windows would only shimmer. No light is drawn smaller than this
	// many pixels, across and up on their own: a facade is mostly seen from below.
	vec2 level = max(log2(pixel * 2.5), vec2(0.0));
	vec2 fine = exp2(floor(level));
	vec2 merge = smoothstep(0.25, 1.0, fract(level));
	vec3 light = windows_at(grid, pixel, fine, dusk);
	if (merge.x > 0.0 && merge.y == 0.0) {
		light = mix(light, windows_at(grid, pixel, fine * vec2(2.0, 1.0), dusk), merge.x);
	} else if (merge.y > 0.0 && merge.x == 0.0) {
		light = mix(light, windows_at(grid, pixel, fine * vec2(1.0, 2.0), dusk), merge.y);
	} else if (merge.x > 0.0) {
		light = mix(
				mix(light, windows_at(grid, pixel, fine * vec2(2.0, 1.0), dusk), merge.x),
				mix(windows_at(grid, pixel, fine * vec2(1.0, 2.0), dusk),
						windows_at(grid, pixel, fine * 2.0, dusk), merge.x),
				merge.y);
	}
	return light * window_energy;
}

/// Lamps on a ledge, washing the wall above them.
float washed(float along, float up, float reach) {
	float beam = 0.5 + 0.5 * cos(along * TAU / 8.0);
	float soft = smoothstep(0.2, 0.5, fwidth(along) / 8.0);
	return exp(-up / reach) * mix(mix(1.0, beam, exp(-up / (reach * 1.5))), 0.7, soft);
}

float wear_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(cell, seed), hash(cell + vec2(1,0), seed), f.x),
			mix(hash(cell + vec2(0,1), seed), hash(cell + vec2(1,1), seed), f.x), f.y);
}

/// THREE AGES. The city grew upwards, and whoever could moved out of the smoke: the bottom is the oldest and
/// has been mended ever since, the middle is a works, the top was built last and is washed.
vec3 dressed(vec3 day, vec2 at, float altitude, vec2 up, inout float has_windows, inout float rough) {
	float grey = dot(day, vec3(0.30, 0.59, 0.11));
	vec2 px = max(fwidth(at), vec2(0.001));
	float near = 1.0 - smoothstep(0.4, 2.2, max(px.x, px.y));

	// Doggerland: raw concrete under soot. It hangs in long tongues from the line the smog stands at, and what
	// fell off has been closed with whatever there was.
	float tongue = wear_noise(vec2(at.x * 0.16, altitude * 0.006));
	float soot = smoothstep(120.0, 980.0, altitude + (tongue - 0.5) * 420.0);
	vec3 low = mix(vec3(0.150, 0.130, 0.102), vec3(0.040, 0.034, 0.029), soot) * (0.55 + grey * 3.2);
	vec2 patch_at = floor(vec2(at.x / BAY, at.y / (STOREY * 1.0)));
	float mended = step(0.86 - 0.10 * tongue, hash(patch_at, seed)) * step(altitude, 940.0);
	float kind = hash(patch_at + 31.0, seed);
	vec3 sheet = kind < 0.4 ? vec3(0.150, 0.062, 0.032) : kind < 0.65 ? vec3(0.070, 0.105, 0.098) : kind < 0.85 ? vec3(0.165, 0.118, 0.055) : vec3(0.120, 0.122, 0.116);
	float ribs = mix(1.0, 0.72 + 0.28 * step(0.5, fract(at.x * 3.0)), near);
	low = mix(low, sheet * ribs * (0.6 + 0.6 * tongue), mended * 0.85);
	has_windows *= 1.0 - mended * (1.0 - up.x - up.y);

	// Manifold: painted steel. Every works has a colour of its own, in broad bands one can name from afar.
	float band = floor(altitude / 124.0);
	float coat = hash(vec2(band, 5.0), tower);
	vec3 works = family == 0.0 ? vec3(0.090, 0.215, 0.235) : family == 1.0 ? vec3(0.350, 0.125, 0.048) : vec3(0.410, 0.255, 0.075);
	vec3 mid = mix(vec3(0.150, 0.178, 0.195), works, step(0.52, coat) * 0.85) * (0.42 + grey * 4.2);
	float line = 1.0 - smoothstep(2.4, 2.8 + px.y, abs(mod(altitude, 124.0) - 3.0));
	mid = mix(mid, vec3(0.52, 0.40, 0.13), line * 0.75);

	// Glare: white panels eight metres wide, thin joints, glass that is only sky.
	vec2 panel = abs(fract(vec2(at.x / 8.0, at.y / 12.0) + 0.5) - 0.5) * vec2(8.0, 12.0);
	float joint = (1.0 - smoothstep(0.05, 0.10 + max(px.x, px.y), min(panel.x, panel.y))) * near;
	vec3 white = vec3(0.80, 0.82, 0.84) * mix(0.80, 1.0, smoothstep(0.04, 0.16, grey));
	white = mix(white, vec3(0.085, 0.135, 0.185), (1.0 - smoothstep(0.050, 0.105, grey)) * 0.90);
	white *= 1.0 - joint * 0.30;
	// What comes up through the clouds has left a rim on its feet.
	white *= mix(vec3(0.72, 0.68, 0.60), vec3(1.0), smoothstep(2470.0, 2640.0, altitude + (tongue - 0.5) * 160.0));
	rough = mix(mix(max(rough, 0.90), rough, up.x), min(rough, 0.55), up.y);
	return low * (1.0 - up.x - up.y) + mid * up.x + white * up.y;
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	face = int(round(COLOR.r * 255.0));
	extent = UV2;
	foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - UV.y;
	tower = hash(floor(origin.xz), 0.0);
	// Neighbours share a construction era. The exposed outer city uses
	// light precast panels, the dense inner blocks use smoked glazing.
	district = hash(floor((origin.xz + 120.0) / 380.0), 0.38);
	exposed = smoothstep(750.0, 1550.0, length(origin.xz));
	family = floor(fract(district + tower * 0.42) * 3.0);
	seed = fract(tower + dot(NORMAL, vec3(0.317, 0.0, 0.634)) + UV2.y * 0.0137);
}

void fragment() {
	// Lamps outside come on early and burn all night.
	float dusk = smoothstep(0.0, 0.25, city_lights);
	// Cores, housing and workshops have different structural rhythms.
	// A continuous service riser faces the street. The side returns are blind.
	vec3 concrete = mix(vec3(0.085,0.117,0.135), vec3(0.243,0.232,0.183), tower);
	concrete = mix(concrete, mix(vec3(0.075,0.128,0.16), vec3(0.33,0.30,0.238), exposed), 0.53);
	vec3 iron = vec3(0.026,0.041,0.057);
	vec3 accent = family == 0.0 ? vec3(0.052,0.186,0.177) :
			(family == 1.0 ? vec3(0.355,0.081,0.031) : vec3(0.42,0.245,0.068));
	vec3 day = concrete;
	float emission_mask = 1.0;
	float rough = 0.87;
	vec3 navigation = vec3(0.0);
	if (show_streaming) {
		day = texture(albedo_texture, UV).rgb;
	} else if (face == FACE_WALL) {
		vec2 grid = vec2((UV.x - mod(extent.x, BAY) * 0.5) / BAY, UV.y / STOREY);
		vec2 px = max(fwidth(grid), vec2(1e-4));
		float clear = 1.0 - smoothstep(0.18, 0.60, max(px.x, px.y));
		float edge = min(UV.x, extent.x - UV.x);
		float across = seed < 0.5 ? UV.x : extent.x - UV.x;
		float run = family == 0.0 ? 48.0 : (family == 1.0 ? 76.0 : 104.0);
		// Whole banks of floors share glazing, interrupted by a recessed
		// mechanical gallery. Keep this large rhythm past the window LOD.
		float group = floor(UV.y / run);
		float era = hash(vec2(group, 0.0), tower);
		float width = mix(0.19, 0.39, district) * extent.x;
		float wing = 1.0 - smoothstep(width, width + 1.2, across);
		float curtain = mix(wing, 1.0 - wing, step(0.69, era));
		float lift = family == 0.0 ? 0.20 : (family == 1.0 ? 0.62 : 0.76);
		float riser = abs(across - lift * extent.x);
		float service = mod(UV.y, run);
		float floor_px = px.y * STOREY;
		float panel = 1.0 - smoothstep(1.6, 1.75 + floor_px, service);
		panel *= 1.0 - smoothstep(1.5, 6.0, floor_px);
		// The light edge and deep reveal stay on opposite sides of each pane.
		vec2 at = fract(grid);
		vec2 start = family == 0.0 ? vec2(0.063,0.15) :
				(family == 1.0 ? vec2(0.19,0.11) : vec2(0.045,0.33));
		vec2 end = family == 0.0 ? vec2(0.937,0.84) :
				(family == 1.0 ? vec2(0.81,0.91) : vec2(0.955,0.81));
		vec2 pane = covered(at, px, start, end);
		float inner = step(3.8, edge) * step(5.0, extent.y - UV.y);
		float glass = pane.x * pane.y * inner * clear;
		float sky = smoothstep(-0.56, 0.72, -(mat3(INV_VIEW_MATRIX) * VIEW).y);
		vec3 reflection = mix(vec3(0.019,0.036,0.048), vec3(0.093,0.174,0.21), sky);
		float soffit = smoothstep(0.12,0.68,at.y);
		vec3 skin = mix(concrete, vec3(0.033,0.071,0.094), curtain * (0.8 - 0.3 * exposed));
		skin *= mix(0.68, 1.18, era);
		day = mix(skin, reflection * (1.0 - 0.64 * soffit), glass);
		float gallery = 1.0 - smoothstep(3.6, 4.1 + floor_px, service);
		gallery *= 1.0 - smoothstep(2.0, 9.0, floor_px);
		day = mix(day, iron * 0.52, gallery);
		day *= 0.72 + 0.28 * smoothstep(0.0, 0.15, UV.y / extent.y);
		rough = mix(rough, 0.32, glass);
		float beam = abs(fract(grid.x / 3.0) - 0.5);
		day *= 1.0 - (1.0 - smoothstep(0.022,0.051,beam)) * clear * 0.46;
		day *= 1.0 - 0.36 * exp(-service * 0.22);
		day = mix(day, iron, panel);
		float spine = 1.0 - smoothstep(2.9, 3.2 + 2.0 * px.x, riser);
		float rail = 1.0 - smoothstep(0.36, 0.65 + px.x, abs(riser - 2.05));
		day = mix(day, mix(iron, accent, 0.22 + 0.78 * rail), spine);
		day = mix(iron, day, smoothstep(0.6, 2.5, edge));
		emission_mask = (1.0 - spine) * (1.0 - gallery);
		// A group of floors for people at the foot, machinery directly above it.
		float plinth = 1.0 - smoothstep(9.0, 10.0 + floor_px, UV.y);
		day = mix(day, mix(iron, accent, 0.52 * rail + 0.14), plinth);
		day *= 0.65 + 0.35 * smoothstep(0.0, 5.0, UV.y);
		float sill = (1.0 - smoothstep(0.23, 0.33 + floor_px, abs(UV.y - 6.7))) * inner;
		navigation = sodium * (sill + rail * spine * panel * 1.7) * (0.48 + dusk);
		emission_mask *= 1.0 - plinth;
	} else if (face == FACE_TRANSFER) {
		// Cladding, expansion joints and a continuous intake above the entrance.
		vec2 pitch = vec2(2.0, 1.0);
		vec2 tile = UV / pitch;
		vec2 px = max(fwidth(tile), vec2(0.001));
		vec2 joint = covered(fract(tile), px, vec2(0.014), vec2(0.986));
		float patina = hash(floor(tile), seed);
		float height = UV.y / extent.y;
		float pier = 1.0 - smoothstep(0.33, 0.47 + px.x, abs(mod(UV.x, 8.0) - 4.0));
		float vent = smoothstep(0.81, 0.83, height) * (1.0 - smoothstep(0.93, 0.95, height));
		float grill = (1.0 - smoothstep(0.04, 0.22, px.y)) * cos(UV.y * 30.0);
		day = concrete * (0.36 + joint.x * joint.y * (0.39 + patina * 0.42));
		day = mix(day, iron * (0.8 + grill * 0.55), vent);
		day = mix(day, mix(iron, accent, 0.24), pier);
		// Recessed amber clerestory above the canopy, behind the piers.
		float slot = smoothstep(0.67, 0.69, height) * (1.0 - smoothstep(0.77, 0.79, height));
		float bay = floor(UV.x / 2.0);
		float occupied = hash(vec2(bay, 1.0), seed);
		day = mix(day, iron, slot);
		navigation = sodium * slot * joint.x * (1.0 - pier) * smoothstep(0.25, 0.8, occupied) * (0.5 + dusk);
		day *= 0.52 + 0.48 * smoothstep(0.32, 0.48, height);
		rough = 0.68;
	} else if (face >= FACE_TREAD && face <= FACE_SUMP) {
		// Equipment is LOD0 only. Filter the small scratches before they alias.
		vec2 px = max(fwidth(UV), vec2(0.0001));
		float fine = 1.0 - smoothstep(0.009, 0.052, max(px.x, px.y));
		// Different elevations break up repetition between stacked louvres.
		vec2 sample_uv = UV + vec2(fract(foot * 0.381), fract(foot * 0.177)) * 6.0;
		float dirt = wear_noise(sample_uv * vec2(7.0, 4.0));
		float grit = mix(0.5, wear_noise(sample_uv * 47.0), fine);
		vec2 edge = min(UV, extent - UV);
		float exposed_edge = 1.0 - smoothstep(0.003, 0.018, min(edge.x, edge.y));
		vec3 alloy = vec3(0.32, 0.33, 0.30);
		if (face == FACE_TREAD) {
			float across = UV.x - extent.x * 0.5;
			float track = abs(across + 0.18 * sin(UV.y * 2.1) + (dirt - 0.5) * 0.6);
			float polished = 1.0 - smoothstep(0.36, 1.36, track + (grit - 0.5) * 0.4);
			float groove = 1.0 - smoothstep(0.002, 0.014, abs(fract(UV.y * 6.0) - 0.5) / 6.0);
			float stripe = 1.0 - smoothstep(0.035, 0.043, abs(edge.x - 0.17));
			day = mix(iron, alloy, polished * (0.13 + 0.29 * grit));
			day = mix(day, vec3(0.58,0.29,0.06), stripe * smoothstep(0.28,0.52,dirt + grit * 0.15));
			day *= 1.0 - groove * fine * (0.72 - 0.47 * polished);
			rough = 0.86 - 0.25 * polished + 0.08 * grit;
		} else if (face == FACE_SUMP) {
			float flow = wear_noise(UV * vec2(29.0, 1.4));
			float stain = smoothstep(0.24, 0.88, flow + 0.54 * UV.y + dirt * 0.18);
			day = mix(iron, vec3(0.082,0.039,0.018), stain * 0.72);
			day *= 1.0 - stain * 0.62;
			rough = 0.83 - stain * 0.42;
		} else {
			float scratch = wear_noise(sample_uv * vec2(7.0, 95.0));
			float chips = smoothstep(0.71, 0.96, grit * 0.6 + scratch * 0.4 + exposed_edge * 0.29);
			chips *= face == FACE_REPAIR ? 0.13 : 0.79;
			vec3 paint = face == FACE_REPAIR ? vec3(0.11,0.19,0.175) : vec3(0.073,0.091,0.105);
			day = mix(paint * (0.63 + dirt * 0.55), alloy, chips * fine);
			rough = 0.67 - chips * fine * 0.31;
		}
	} else if (face == FACE_DIFFUSER) {
		day = vec3(0.83, 0.62, 0.33);
		navigation = vec3(3.0, 1.94, 0.81);
	} else if (face == FACE_WARNING || face == FACE_STENCIL) {
		day = face == FACE_WARNING ? vec3(0.82, 0.31, 0.033) : vec3(0.72, 0.77, 0.71);
		navigation = day * (0.12 + 0.22 * dusk);
	} else if (face >= FACE_PRECAST && face <= FACE_HATCH) {
		// Metre UVs. Fade each frequency before the joints become subpixel.
		vec2 px = max(fwidth(UV), vec2(0.001));
		vec2 pitch = face == FACE_COPPER ? vec2(6.0, 3.0) : vec2(8.0, 4.0);
		vec2 cell = UV / pitch;
		vec2 edge = abs(fract(cell + 0.5) - 0.5) * pitch;
		vec2 fade = 1.0 - smoothstep(pitch * 0.13, pitch * 0.48, px);
		vec2 joints = (1.0 - smoothstep(vec2(0.015), vec2(0.058) + px * 0.48, edge))
				* fade * min(vec2(1.0), 0.24 / px);
		float seam = max(joints.x, joints.y);
		float batch = hash(floor(cell), seed);
		float column = hash(vec2(floor(cell.x), seed), tower);
		float cap = max(0.0, extent.y - UV.y);
		float trail = exp(-cap / (2.0 + 18.0 * column)) * fade.x;
		float streak = hash(vec2(floor(UV.x * 2.5), 1.0), seed);
		float fine = 1.0 - smoothstep(0.08, 0.45, px.x);
		float runoff = trail * (0.24 + 0.6 * exp(-edge.x * 1.4)
				+ fine * 0.32 * streak * streak);
		float drip = hash(vec2(floor(UV.x * 0.6), 3.0), seed);
		runoff += drip * drip * exp(-cap * 0.065) * 0.37 * (1.0 - smoothstep(0.4, 1.5, px.x));
		float apron = exp(-UV.y * 0.38);
		vec3 stone = vec3(0.103,0.126,0.139);
		vec3 bronze = mix(vec3(0.186,0.084,0.044), vec3(0.051,0.102,0.094),
				clamp(runoff + 0.26 * apron, 0.0, 1.0));
		day = face == FACE_COPPER ? bronze : stone;
		if (face == FACE_LOUVRE) {
			float slat = 0.5 + 0.5 * cos(UV.y * 6.28318 / 1.2);
			day = iron * (1.32 + slat * (1.0 - smoothstep(0.12, 0.54, px.y)));
		}
		day *= 1.0 + (batch - 0.5) * 0.42 * fade.x * fade.y;
		day *= (1.0 - seam * 0.49) * (1.0 - 0.51 * runoff - 0.24 * apron);
		rough = clamp(0.63 + runoff * 0.2 + seam * 0.14 - apron * 0.19, 0.3, 0.98);
		if (face == FACE_HATCH) {
			vec2 door = vec2(abs(UV.x - extent.x * 0.5), UV.y);
			float split = 1.0 - smoothstep(0.018, 0.035 + px.x, door.x);
			float port = 1.0 - smoothstep(0.0, 0.045 + px.x,
					max(abs(door.x - 0.77) - 0.41, abs(door.y - 1.62) - 0.26));
			day = mix(stone, iron, max(split, port));
			float scuff = wear_noise(UV * vec2(6.0, 32.0));
			float kick = (1.0 - smoothstep(0.08, 0.57, UV.y)) * smoothstep(0.39, 0.83, scuff);
			day = mix(day, vec3(0.29,0.26,0.22), kick * (1.0 - split) * fade.x);
			day *= 1.0 - 0.63 * (1.0 - smoothstep(0.16, 0.21, UV.y));
			float strip = 1.0 - smoothstep(0.055, 0.11 + px.y, abs(cap - 0.34));
			navigation = cold_white * port * 0.12 + sodium * strip * min(1.0, 0.18 / px.y) * (0.55 + dusk);
		}
	} else if (face == FACE_BAND || face >= FACE_STEEL) {
		float span = max(fwidth(UV.y), 0.001);
		float rib = smoothstep(0.31, 0.47, abs(fract(UV.y / 2.6) - 0.5));
		rib *= 1.0 - smoothstep(0.2, 1.4, span);
		day = mix(iron, concrete, face == FACE_STEEL ? 0.45 : 0.08);
		if (face == FACE_OXIDE) {
			day = accent;
		} else if (face == FACE_SCREEN || face == FACE_BAND) {
			day += concrete * 0.48 * rib;
		} else if (face == FACE_GLASS) {
			day += vec3(0.018,0.067,0.085);
			float band = mod(UV.y, 19.0);
			navigation = mix(sodium, cold_white, tower) * dusk *
					(1.0 - smoothstep(0.45, 0.7 + span, band)) / (1.0 + span);
		}
		rough = 0.52;
	} else if (face == FACE_PILING) {
		// The bottom twenty metres of a piling are buried below the shelf.
		float h = UV.y - 20.0;
		float tide = h + 0.12 * sin(UV.x * 3.6 + tower * 12.0) + 0.04 * sin(UV.x * 17.0);
		float stain = 1.0 - smoothstep(0.14, 1.36, tide);
		float rim = 1.0 - smoothstep(0.08, 0.34, tide);
		float run = hash(vec2(floor(UV.x * 4.0), tower), seed);
		day *= 1.0 - 0.24 * run * (1.0 - smoothstep(0.8, 4.0, h));
		day = mix(day, vec3(0.028,0.049,0.055), stain * 0.68);
		day = mix(day, vec3(0.39,0.54,0.59), rim * (0.23 + 0.61 * run));
		rough = mix(0.86, 0.43, stain);
	} else if (face == FACE_UNDERSIDE || face >= FACE_PORTAL) {
		day *= 0.54;
	}
	float altitude = foot + UV.y;
	vec2 up = stratum(altitude);
	if (!show_streaming && face != FACE_PILING && face != FACE_DIFFUSER) {
		day = dressed(day, UV, altitude, up, emission_mask, rough);
	}
	// White stays white under the moon.
	ALBEDO = mix(day, mix(night_wall, vec3(0.42, 0.46, 0.54), up.y), dusk * mix(0.88, 0.62, up.y));
	ROUGHNESS = rough;
	EMISSION = navigation;

	if (face == FACE_PORTAL) {
		// It is dark in there at noon too. Lamps run along it in rows, and each lights the
		// wall round it.
		vec3 lamp = mix(sodium, cold_white, 0.25 + 0.75 * highness(foot));
		vec2 grid = vec2(UV.x / 7.0, (UV.y - extent.y * 0.5) / (extent.y * 0.34) + 0.5);
		vec2 lit = covered(fract(grid), max(fwidth(grid), vec2(1e-4)), vec2(0.18, 0.46), vec2(0.82, 0.54));
		float row = abs(fract(grid.y) - 0.5);
		EMISSION = lamp * (lit.x * lit.y * 2.6 + 0.10 * exp(-row * 5.0)) * mix(0.7, 1.0, dusk);
	} else if (face == FACE_RIM) {
		// Dark steel with a row of lamps let into it, on every side of the bar.
		vec3 lamp = mix(vec3(1.0, 0.62, 0.22), vec3(0.45, 0.86, 0.95), highness(foot));
		vec2 on_bar = extent.x > extent.y ? UV : UV.yx;
		vec2 grid = vec2(on_bar.x / 2.7, on_bar.y / min(extent.x, extent.y));
		vec2 lit = covered(fract(grid), max(fwidth(grid), vec2(1e-4)), vec2(0.05, 0.34), vec2(0.95, 0.66));
		ALBEDO = vec3(0.045, 0.055, 0.066);
		EMISSION = lamp * (lit.x * lit.y * mix(1.3, 4.0, dusk) + 0.12 * exp(-abs(grid.y - 0.5) * 6.0));
	} else if (city_lights > 0.001 && face > 0) {
		float high = highness(foot + UV.y);
		float below_top = extent.y - UV.y;
		vec3 lamp = mix(sodium, cold_white, high) * dusk * structure_energy;

		if (face == FACE_WALL) {
			float carry = 1.0 + window_carry * smoothstep(1000.0, 3000.0, length(VERTEX));
			EMISSION = navigation + windows(UV, dusk) * carry * emission_mask + lamp * washed(UV.x, below_top, 14.0)
					* smoothstep(1500.0, 2400.0, foot + extent.y);
		} else if (face == FACE_BAND) {
			float powered = step(fract(tower * 3.77), mix(0.6, 1.0, high));
			EMISSION = lamp * washed(UV.x, UV.y, extent.y * 0.2) * powered;
		} else if (face == FACE_PILING) {
			EMISSION = lamp * exp(-max(below_top - 6.0, 0.0) / 8.0) * 0.2;
		} else if (face == FACE_UNDERSIDE) {
			vec2 grid = UV / 8.0;
			vec2 lit = covered(fract(grid), max(fwidth(grid), vec2(1e-4)), vec2(0.40, 0.25), vec2(0.60, 0.75));
			float works = step(hash(floor(grid), tower), 0.6);
			EMISSION = lamp * (lit.x * lit.y * works * 1.6 + 0.04);
		}
	}
}
