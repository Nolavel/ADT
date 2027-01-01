shader_type spatial;
render_mode cull_back, shadows_disabled;

// Signs and boards of the Manifold (world/city_lights/neon_signs.gd). A box each: what faces out burns, the rest is
// tin. The colour says the trade. INSTANCE_CUSTOM: which word or picture, which colour, a number of its own.
//   UV     on the face, 0 to 1, up is 1
//   UV2.x  1 on a face that burns

global uniform float city_lights;
#include "res://vfx/shaders/air_notice.gdshaderinc"

uniform sampler2D drawing : filter_linear_mipmap, repeat_disable;
/// How many lie side by side on the sheet, and one over the other.
uniform vec2 cells = vec2(2.0, 16.0);
/// A board is a picture made of lines, and says something else to whoever stands near it.
uniform float is_board = 0.0;
uniform float says = -1.0;
uniform float says_trade = 0.0;
/// How many of them listen.
uniform float listening = 0.55;
/// And how many of those near by show whom the city looks for, while it does.
uniform float on_air = 0.35;
/// 1 as the picture changes, 0 soon after.
uniform float torn : hint_range(0.0, 1.0) = 0.0;
uniform vec3 listener = vec3(0.0);
uniform float hears = 170.0;
uniform float energy = 3.2;
uniform float by_day = 0.55;

/// Work, food, a roof, the body, money, up there.
const vec3 TRADES[6] = { vec3(0.10, 0.95, 0.78), vec3(1.0, 0.46, 0.07), vec3(0.62, 0.20, 1.0), vec3(1.0, 0.12, 0.20), vec3(1.0, 0.07, 0.50), vec3(0.86, 0.93, 1.0) };

varying flat vec4 mine;
varying flat float is_near;
varying flat float is_air;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

void vertex() {
	mine = INSTANCE_CUSTOM;
	is_near = is_board * step(-0.5, says) * step(distance(MODEL_MATRIX[3].xyz, listener), hears)
			* step(hash(mine.z * 31.0), listening);
	is_air = is_board * step(-0.5, air_picture) * step(distance(MODEL_MATRIX[3].xyz, listener), hears * 2.0)
			* step(hash(mine.z * 57.0), on_air);
}

void fragment() {
	ALBEDO = vec3(0.045, 0.05, 0.06);
	ROUGHNESS = 0.6;
	if (UV2.x > 0.5) {
		float which = is_near > 0.5 ? says : mine.x;
		vec2 at = clamp(UV, 0.004, 0.996);
		at.y = 1.0 - at.y;
		if (is_board > 0.5) {
			// Now and then a line slips, and all of them do while the picture changes.
			float slip = is_near * torn * 0.3 + 0.06 * step(0.985, hash(floor(TIME * 9.0) + mine.z * 53.0));
			at.x = fract(at.x + (hash(floor(at.y * 36.0) + floor(TIME * 24.0)) - 0.5) * slip);
		}
		vec2 cell = vec2(mod(which, cells.x), floor(which / cells.x));
		// By the size of a dot on the screen before anything slipped, or a torn line is one grey smear.
		vec3 seen = textureGrad(drawing, (cell + at) / cells, dFdx(UV) / cells, dFdy(UV) / cells).rgb;
		vec3 color = TRADES[int((is_near > 0.5 ? says_trade : mine.y) + 0.5)];
		if (is_air > 0.5) {
			vec2 down = vec2(1.0, -1.0);
			seen.rg = air_notice(at, dFdx(UV) * down, dFdy(UV) * down);
			color = vec3(1.0, 0.16, 0.08);
		}
		vec3 light = color * seen.g * 0.22 + mix(color, vec3(1.0), 0.35) * seen.r;
		// One in four is a lit plate with dark letters.
		if (is_board < 0.5 && fract(mine.z * 13.7) < 0.25) {
			light = color * 0.34 * (1.0 - seen.r);
		}
		// One in nine has a bad contact.
		float bad = step(hash(mine.z * 7.0), 0.11);
		float beat = mix(1.0, 0.25 + 0.75 * step(0.35, hash(floor(TIME * 13.0) + mine.z * 17.0)), bad * step(0.55, fract(TIME * 0.13 + mine.z)));
		if (is_board > 0.5) {
			float pixel = fwidth(UV.y) * 90.0;
			float row = mix(0.62 + 0.38 * cos(UV.y * 90.0 * 6.28318), 0.70, smoothstep(0.2, 0.6, pixel));
			light = (light + color * 0.055) * row * 0.8;
		} else {
			light += color * 0.05;
		}
		EMISSION = light * energy * beat * mix(by_day, 1.0, smoothstep(0.0, 0.25, city_lights));
		ALBEDO = vec3(0.012);
	}
}
