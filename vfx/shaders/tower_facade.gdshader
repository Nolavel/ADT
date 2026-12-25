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
	if (max(level.x, level.y) > 0.0) {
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

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	face = int(round(COLOR.r * 255.0));
	extent = UV2;
	foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - UV.y;
	tower = hash(floor(origin.xz), 0.0);
	seed = fract(tower + dot(NORMAL, vec3(0.317, 0.0, 0.634)) + UV2.y * 0.0137);
}

void fragment() {
	// Lamps outside come on early and burn all night.
	float dusk = smoothstep(0.0, 0.25, city_lights);
	// Broad, cool concrete bays. Filter the glazing out before it aliases.
	vec3 day = mix(vec3(0.085, 0.112, 0.142), vec3(0.186, 0.193, 0.181), tower);
	if (show_streaming) {
		day = texture(albedo_texture, UV).rgb;
	} else if (face == FACE_WALL && dusk < 1.0) {
		vec2 grid = vec2((UV.x - mod(extent.x, BAY) * 0.5) / BAY, UV.y / STOREY);
		vec2 pixel = max(fwidth(grid), vec2(1e-4));
		vec2 pane = covered(fract(grid), pixel, PANE_FROM, PANE_TO);
		float visible = 1.0 - smoothstep(0.18, 0.52, max(pixel.x, pixel.y));
		float inside = step(BAY, min(UV.x, extent.x - UV.x)) * step(2.0 * STOREY, extent.y - UV.y);
		day *= 1.0 - 0.46 * pane.x * pane.y * visible * inside;
	} else if (face == FACE_BAND || face == FACE_UNDERSIDE || face >= FACE_PORTAL) {
		day *= 0.54;
	}
	ALBEDO = mix(day, night_wall, dusk);
	ROUGHNESS = 1.0;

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
			EMISSION = windows(UV, dusk) * carry + lamp * washed(UV.x, below_top, 14.0)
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
